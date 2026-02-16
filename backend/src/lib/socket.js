let io = null;

export function setIo(server) {
  io = server;
}

export function emitOrderUpdate(orderId, payload) {
  if (io) io.to(`order:${orderId}`).emit('order-update', payload);
}
