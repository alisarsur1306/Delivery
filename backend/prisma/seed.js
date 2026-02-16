import { PrismaClient } from '@prisma/client';
import bcrypt from 'bcryptjs';

const prisma = new PrismaClient();

async function main() {
  const hashed = await bcrypt.hash('password123', 10);
  const consumer = await prisma.user.upsert({
    where: { email: 'consumer@test.com' },
    update: {},
    create: { email: 'consumer@test.com', password: hashed, name: 'Test Consumer', role: 'CONSUMER' },
  });
  const courier = await prisma.user.upsert({
    where: { email: 'courier@test.com' },
    update: {},
    create: { email: 'courier@test.com', password: hashed, name: 'Test Courier', role: 'COURIER' },
  });
  const merchantUser = await prisma.user.upsert({
    where: { email: 'merchant@test.com' },
    update: {},
    create: { email: 'merchant@test.com', password: hashed, name: 'Test Merchant', role: 'MERCHANT' },
  });
  const merchant = await prisma.merchant.upsert({
    where: { userId: merchantUser.id },
    update: {},
    create: {
      name: 'Pizza Place',
      address: '123 Main St',
      isOpen: true,
      userId: merchantUser.id,
    },
  });
  const existing = await prisma.product.findFirst({ where: { merchantId: merchant.id } });
  if (!existing) {
    await prisma.product.createMany({
      data: [
        { name: 'Margherita Pizza', price: 29.9, category: 'Pizza', merchantId: merchant.id },
        { name: 'Caesar Salad', price: 24.5, category: 'Salads', merchantId: merchant.id },
      ],
    });
  }
  console.log('Seed done:', { consumer: consumer.email, courier: courier.email, merchant: merchantUser.email });
}

main()
  .then(() => prisma.$disconnect())
  .catch((e) => { console.error(e); prisma.$disconnect(); process.exit(1); });
