import { Router } from 'express';
import { prisma } from '../lib/prisma.js';
import { authMiddleware, requireRole } from '../middleware/auth.js';
import { emitOrderUpdate } from '../lib/socket.js';

const router = Router();

router.post('/assign', authMiddleware, requireRole('COURIER'), async (req, res) => {
  try {
    const { orderId } = req.body;
    if (!orderId) return res.status(400).json({ error: 'orderId required' });
    const order = await prisma.order.findUnique({
      where: { id: orderId },
      include: { delivery: true, merchant: true },
    });
    if (!order) return res.status(404).json({ error: 'Order not found' });
    if (order.status !== 'ACCEPTED') {
      return res.status(400).json({ error: 'Order must be ACCEPTED to assign' });
    }
    if (order.delivery) return res.status(400).json({ error: 'Order already assigned' });
    if (!order.merchant.isOpen) return res.status(400).json({ error: 'Merchant is closed' });

    const delivery = await prisma.delivery.create({
      data: { orderId, courierId: req.userId, status: 'ASSIGNED' },
      include: {
        order: { include: { merchant: true, items: { include: { product: true } } } },
        courier: { select: { id: true, name: true } },
      },
    });
    emitOrderUpdate(orderId, { order: delivery.order, delivery, event: 'assigned' });
    return res.status(201).json(delivery);
  } catch (e) {
    return res.status(500).json({ error: e.message });
  }
});

router.patch('/:id/status', authMiddleware, requireRole('COURIER'), async (req, res) => {
  try {
    const { status } = req.body;
    const valid = ['PICKED_UP', 'ON_THE_WAY', 'DELIVERED'];
    if (!valid.includes(status)) return res.status(400).json({ error: 'Invalid status' });
    const delivery = await prisma.delivery.findFirst({
      where: { id: req.params.id, courierId: req.userId },
      include: { order: true },
    });
    if (!delivery) return res.status(404).json({ error: 'Delivery not found' });
    const updated = await prisma.delivery.update({
      where: { id: req.params.id },
      data: { status },
      include: { order: true, courier: { select: { id: true, name: true } } },
    });
    if (status === 'DELIVERED') {
      await prisma.order.update({
        where: { id: delivery.orderId },
        data: { status: 'DELIVERED' },
      });
    }
    emitOrderUpdate(delivery.orderId, { delivery: updated, order: updated.order, event: 'delivery-status' });
    return res.json(updated);
  } catch (e) {
    return res.status(500).json({ error: e.message });
  }
});

export default router;
