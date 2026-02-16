import express from 'express';
import cors from 'cors';
import { authLimiter, apiLimiter, speedLimiter } from './middleware/rateLimiter.js';
import authRoutes from './routes/auth.js';
import merchantsRoutes from './routes/merchants.js';
import productsRoutes from './routes/products.js';
import ordersRoutes from './routes/orders.js';
import deliveriesRoutes from './routes/deliveries.js';
import etaRoutes from './routes/eta.js';

const app = express();

// Trust proxy (e.g. Render, Nginx) so X-Forwarded-For is used for rate limiting and IP
app.set('trust proxy', 1);

// Configure Express CORS - allowed list + any http://localhost:* for Flutter web dev
const allowedOrigins = process.env.ALLOWED_ORIGINS
  ? process.env.ALLOWED_ORIGINS.split(',').map(origin => origin.trim())
  : ['http://localhost:3000', 'http://localhost:5000'];
const localhostOrigin = /^https?:\/\/localhost(:\d+)?$/;

app.use(cors({
  origin: (origin, callback) => {
    if (!origin) return callback(null, true);
    if (allowedOrigins.includes(origin) || localhostOrigin.test(origin)) return callback(null, true);
    callback(new Error('Not allowed by CORS'));
  },
  credentials: true
}));
app.use(express.json());

// Apply speed limiter to gradually slow down excessive requests
app.use(speedLimiter);

// Apply general API rate limiting to all routes
app.use('/api', apiLimiter);

// Apply stricter rate limiting to auth endpoints
app.use('/api/auth/login', authLimiter);
app.use('/api/auth/register', authLimiter);

app.use('/api/auth', authRoutes);
app.use('/api/merchants', merchantsRoutes);
app.use('/api/products', productsRoutes);
app.use('/api/orders', ordersRoutes);
app.use('/api/deliveries', deliveriesRoutes);
app.use('/api/eta', etaRoutes);

app.get('/api/health', (req, res) => res.json({ ok: true }));

export default app;
