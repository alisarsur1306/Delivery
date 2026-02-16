import { Router } from 'express';
import { prisma } from '../lib/prisma.js';
import { authMiddleware, requireRole } from '../middleware/auth.js';

const router = Router();

router.get('/', async (req, res) => {
  try {
    const { openOnly, q } = req.query;
    const where = {};
    if (openOnly === 'true') where.isOpen = true;
    if (q) where.name = { contains: q };
    const list = await prisma.merchant.findMany({
      where,
      include: { user: { select: { name: true } } },
    });
    return res.json(list);
  } catch (e) {
    return res.status(500).json({ error: e.message });
  }
});

router.get('/me', authMiddleware, requireRole('MERCHANT'), async (req, res) => {
  try {
    const m = await prisma.merchant.findUnique({
      where: { userId: req.userId },
      include: { products: true },
    });
    if (!m) return res.status(404).json({ error: 'Merchant not found' });
    return res.json(m);
  } catch (e) {
    return res.status(500).json({ error: e.message });
  }
});

router.get('/:id', async (req, res) => {
  try {
    const m = await prisma.merchant.findUnique({
      where: { id: req.params.id },
      include: { user: { select: { name: true } }, products: true },
    });
    if (!m) return res.status(404).json({ error: 'Merchant not found' });
    return res.json(m);
  } catch (e) {
    return res.status(500).json({ error: e.message });
  }
});

router.post('/', authMiddleware, requireRole('MERCHANT'), async (req, res) => {
  try {
    const { name, address, logoUrl } = req.body;
    const existing = await prisma.merchant.findUnique({ where: { userId: req.userId } });
    if (existing) return res.status(400).json({ error: 'Merchant already exists' });
    const merchant = await prisma.merchant.create({
      data: { name: name || 'My Store', address, logoUrl, userId: req.userId },
    });
    return res.json(merchant);
  } catch (e) {
    return res.status(500).json({ error: e.message });
  }
});

router.patch('/:id', authMiddleware, requireRole('MERCHANT'), async (req, res) => {
  try {
    const merchant = await prisma.merchant.findFirst({
      where: { id: req.params.id, userId: req.userId },
    });
    if (!merchant) return res.status(404).json({ error: 'Merchant not found' });
    const { name, address, logoUrl, isOpen } = req.body;
    const updated = await prisma.merchant.update({
      where: { id: req.params.id },
      data: { ...(name != null && { name }), ...(address != null && { address }), ...(logoUrl != null && { logoUrl }), ...(typeof isOpen === 'boolean' && { isOpen }) },
    });
    return res.json(updated);
  } catch (e) {
    return res.status(500).json({ error: e.message });
  }
});

router.post('/:id/toggle-open', authMiddleware, requireRole('MERCHANT'), async (req, res) => {
  try {
    const merchant = await prisma.merchant.findFirst({
      where: { id: req.params.id, userId: req.userId },
    });
    if (!merchant) return res.status(404).json({ error: 'Merchant not found' });
    const updated = await prisma.merchant.update({
      where: { id: req.params.id },
      data: { isOpen: !merchant.isOpen },
    });
    return res.json(updated);
  } catch (e) {
    return res.status(500).json({ error: e.message });
  }
});

export default router;
