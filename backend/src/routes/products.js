import { Router } from 'express';
import { prisma } from '../lib/prisma.js';
import { authMiddleware, requireRole } from '../middleware/auth.js';

const router = Router();

router.get('/merchant/:merchantId', async (req, res) => {
  try {
    const products = await prisma.product.findMany({
      where: { merchantId: req.params.merchantId },
    });
    return res.json(products);
  } catch (e) {
    return res.status(500).json({ error: e.message });
  }
});

router.post('/merchant/:merchantId', authMiddleware, requireRole('MERCHANT'), async (req, res) => {
  try {
    const merchant = await prisma.merchant.findFirst({
      where: { id: req.params.merchantId, userId: req.userId },
    });
    if (!merchant) return res.status(404).json({ error: 'Merchant not found' });
    const { name, price, imageUrl, category } = req.body;
    const product = await prisma.product.create({
      data: { name, price: parseFloat(price) || 0, imageUrl, category, merchantId: merchant.id },
    });
    return res.json(product);
  } catch (e) {
    return res.status(500).json({ error: e.message });
  }
});

router.patch('/:id', authMiddleware, requireRole('MERCHANT'), async (req, res) => {
  try {
    const product = await prisma.product.findFirst({
      where: { id: req.params.id },
      include: { merchant: true },
    });
    if (!product || product.merchant.userId !== req.userId) {
      return res.status(404).json({ error: 'Product not found' });
    }
    const { name, price, imageUrl, category } = req.body;
    const updated = await prisma.product.update({
      where: { id: req.params.id },
      data: { ...(name != null && { name }), ...(price != null && { price: parseFloat(price) }), ...(imageUrl != null && { imageUrl }), ...(category != null && { category }) },
    });
    return res.json(updated);
  } catch (e) {
    return res.status(500).json({ error: e.message });
  }
});

router.delete('/:id', authMiddleware, requireRole('MERCHANT'), async (req, res) => {
  try {
    const product = await prisma.product.findFirst({
      where: { id: req.params.id },
      include: { merchant: true },
    });
    if (!product || product.merchant.userId !== req.userId) {
      return res.status(404).json({ error: 'Product not found' });
    }
    await prisma.product.delete({ where: { id: req.params.id } });
    return res.status(204).end();
  } catch (e) {
    return res.status(500).json({ error: e.message });
  }
});

export default router;
