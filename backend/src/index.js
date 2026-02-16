import 'dotenv/config';
import { createServer } from 'http';
import { Server } from 'socket.io';
import app from './app.js';
import { prisma } from './lib/prisma.js';
import { setIo } from './lib/socket.js';

const PORT = process.env.PORT || 3000;
const httpServer = createServer(app);

// Configure Socket.IO CORS - restrict to allowed origins only
const allowedOrigins = process.env.ALLOWED_ORIGINS
  ? process.env.ALLOWED_ORIGINS.split(',').map(origin => origin.trim())
  : ['http://localhost:3000', 'http://localhost:5000'];

const io = new Server(httpServer, {
  cors: {
    origin: allowedOrigins,
    methods: ['GET', 'POST'],
    credentials: true
  },
});
setIo(io);

io.on('connection', (socket) => {
  socket.on('join-order', (orderId) => {
    if (orderId) socket.join(`order:${orderId}`);
  });
  socket.on('leave-order', (orderId) => {
    if (orderId) socket.leave(`order:${orderId}`);
  });
});

httpServer.listen(PORT, () => {
  console.log(`Server running on http://localhost:${PORT}`);
});

process.on('SIGINT', async () => {
  await prisma.$disconnect();
  process.exit(0);
});
