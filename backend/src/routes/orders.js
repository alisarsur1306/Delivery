import { Router } from 'express';
import { prisma } from '../lib/prisma.js';
import { authMiddleware, requireRole } from '../middleware/auth.js';
import { emitOrderUpdate } from '../lib/socket.js';

const router = Router();

router.get('/', authMiddleware, async (req, res) => {
  try {
    let where = {};
    if (req.role === 'CONSUMER') where.consumerId = req.userId;
    else if (req.role === 'MERCHANT') {
      const merchant = await prisma.merchant.findUnique({ where: { userId: req.userId } });
      if (!merchant) return res.json([]);
      where.merchantId = merchant.id;
    } else if (req.role === 'COURIER') {
      where.delivery = { courierId: req.userId };
    }
    const orders = await prisma.order.findMany({
      where,
      orderBy: { createdAt: 'desc' },
      include: {
        merchant: { select: { id: true, name: true } },
        items: { include: { product: { select: { name: true } } } },
        delivery: { include: { courier: { select: { id: true, name: true, email: true } } } },
      },
    });
    return res.json(orders);
  } catch (e) {
    return res.status(500).json({ error: e.message });
  }
});

router.get('/available-for-courier', authMiddleware, requireRole('COURIER'), async (req, res) => {
  try {
    const orders = await prisma.order.findMany({
      where: {
        status: 'ACCEPTED',
        delivery: null,
        merchant: { isOpen: true },
      },
      orderBy: { createdAt: 'asc' },
      include: {
        merchant: { select: { id: true, name: true, address: true } },
        items: { include: { product: { select: { name: true } } } },
      },
    });
    return res.json(orders);
  } catch (e) {
    return res.status(500).json({ error: e.message });
  }
});

router.get('/:id', authMiddleware, async (req, res) => {
  try {
    const order = await prisma.order.findUnique({
      where: { id: req.params.id },
      include: {
        consumer: { select: { id: true, name: true, email: true } },
        merchant: { select: { id: true, name: true, address: true } },
        items: { include: { product: true } },
        delivery: { include: { courier: { select: { id: true, name: true } } } },
      },
    });
    if (!order) return res.status(404).json({ error: 'Order not found' });
    const merchantWithUser = await prisma.merchant.findUnique({
      where: { id: order.merchantId },
      select: { userId: true },
    });
    const canAccess =
      order.consumerId === req.userId ||
      merchantWithUser?.userId === req.userId ||
      order.delivery?.courierId === req.userId;
    if (!canAccess) return res.status(403).json({ error: 'Forbidden' });
    const { consumer, ...rest } = order;
    return res.json({ ...rest, consumer });
  } catch (e) {
    return res.status(500).json({ error: e.message });
  }
});

router.post('/', authMiddleware, requireRole('CONSUMER'), async (req, res) => {
  try {
    const { merchantId, deliveryAddress, deliveryNotes, items } = req.body;
    if (!merchantId || !deliveryAddress || !Array.isArray(items) || !items.length) {
      return res.status(400).json({ error: 'merchantId, deliveryAddress and items required' });
    }
    const merchant = await prisma.merchant.findUnique({ where: { id: merchantId } });
    if (!merchant || !merchant.isOpen) {
      return res.status(400).json({ error: 'Merchant not found or closed' });
    }
    const productIds = items.map((i) => i.productId);
    const products = await prisma.product.findMany({
      where: { id: { in: productIds }, merchantId },
    });
    const productMap = Object.fromEntries(products.map((p) => [p.id, p]));
    let totalAmount = 0;
    const orderItems = items.map(({ productId, quantity }) => {
      const p = productMap[productId];
      if (!p || quantity < 1) throw new Error('Invalid item');
      const price = p.price;
      totalAmount += price * quantity;
      return { productId, quantity, price };
    });
    const order = await prisma.order.create({
      data: {
        consumerId: req.userId,
        merchantId,
        deliveryAddress,
        deliveryNotes: deliveryNotes || null,
        totalAmount,
        status: 'NEW',
        items: { create: orderItems },
      },
      include: {
        merchant: { select: { id: true, name: true } },
        items: { include: { product: { select: { name: true } } } },
      },
    });
    return res.status(201).json(order);
  } catch (e) {
    return res.status(400).json({ error: e.message });
  }
});

router.post('/:id/accept', authMiddleware, requireRole('MERCHANT'), async (req, res) => {
  try {
    const merchant = await prisma.merchant.findUnique({ where: { userId: req.userId } });
    if (!merchant) return res.status(403).json({ error: 'No merchant' });
    const order = await prisma.order.findFirst({
      where: { id: req.params.id, merchantId: merchant.id, status: 'NEW' },
    });
    if (!order) return res.status(404).json({ error: 'Order not found or not new' });
    const updated = await prisma.order.update({
      where: { id: req.params.id },
      data: { status: 'ACCEPTED' },
      include: { merchant: true, items: { include: { product: true } } },
    });
    emitOrderUpdate(req.params.id, { order: updated, event: 'accepted' });
    return res.json(updated);
  } catch (e) {
    return res.status(500).json({ error: e.message });
  }
});

router.post('/:id/reject', authMiddleware, requireRole('MERCHANT'), async (req, res) => {
  try {
    const merchant = await prisma.merchant.findUnique({ where: { userId: req.userId } });
    if (!merchant) return res.status(403).json({ error: 'No merchant' });
    const order = await prisma.order.findFirst({
      where: { id: req.params.id, merchantId: merchant.id, status: 'NEW' },
    });
    if (!order) return res.status(404).json({ error: 'Order not found or not new' });
    const updated = await prisma.order.update({
      where: { id: req.params.id },
      data: { status: 'REJECTED' },
    });
    emitOrderUpdate(req.params.id, { order: updated, event: 'rejected' });
    return res.json(updated);
  } catch (e) {
    return res.status(500).json({ error: e.message });
  }
});

router.patch('/:id/status', authMiddleware, async (req, res) => {
  try {
    const { status } = req.body;
    const valid = ['PREPARING', 'READY_FOR_PICKUP', 'IN_DELIVERY', 'DELIVERED'];
    if (!valid.includes(status)) return res.status(400).json({ error: 'Invalid status' });

    const order = await prisma.order.findUnique({
      where: { id: req.params.id },
      include: { merchant: true, delivery: true },
    });
    if (!order) return res.status(404).json({ error: 'Order not found' });

    if (req.role === 'MERCHANT') {
      if (order.merchant.userId !== req.userId) return res.status(403).json({ error: 'Forbidden' });
      if (!['PREPARING', 'READY_FOR_PICKUP'].includes(status)) {
        return res.status(400).json({ error: 'Merchant can only set PREPARING or READY_FOR_PICKUP' });
      }
    } else if (req.role === 'COURIER') {
      if (!order.delivery || order.delivery.courierId !== req.userId) {
        return res.status(403).json({ error: 'Forbidden' });
      }
      if (!['IN_DELIVERY', 'DELIVERED'].includes(status)) {
        return res.status(400).json({ error: 'Courier can only set IN_DELIVERY or DELIVERED' });
      }
    } else {
      return res.status(403).json({ error: 'Forbidden' });
    }

    const updated = await prisma.order.update({
      where: { id: req.params.id },
      data: { status },
      include: { merchant: true, items: { include: { product: true } }, delivery: true },
    });
    if (status === 'DELIVERED' && order.delivery) {
      await prisma.delivery.update({
        where: { id: order.delivery.id },
        data: { status: 'DELIVERED' },
      });
    }
    emitOrderUpdate(req.params.id, { order: updated, event: 'status' });
    return res.json(updated);
  } catch (e) {
    return res.status(500).json({ error: e.message });
  }
});

export default router;
