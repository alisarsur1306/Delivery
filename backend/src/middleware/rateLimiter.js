import rateLimit from 'express-rate-limit';
import slowDown from 'express-slow-down';

// Rate limiter for authentication endpoints (stricter)
// 5 attempts per 15 minutes
export const authLimiter = rateLimit({
  windowMs: 15 * 60 * 1000, // 15 minutes
  max: 5, // 5 attempts per window
  message: 'יותר מדי ניסיונות התחברות, אנא נסה שוב מאוחר יותר / Too many login attempts, please try again later',
  standardHeaders: true, // Return rate limit info in the `RateLimit-*` headers
  legacyHeaders: false, // Disable the `X-RateLimit-*` headers
  handler: (req, res) => {
    res.status(429).json({
      error: 'יותר מדי ניסיונות התחברות, אנא נסה שוב מאוחר יותר',
      error_en: 'Too many login attempts, please try again later'
    });
  }
});

// General API rate limiter (100 requests per minute)
export const apiLimiter = rateLimit({
  windowMs: 1 * 60 * 1000, // 1 minute
  max: 100, // 100 requests per minute
  message: 'יותר מדי בקשות, אנא האט / Too many requests, please slow down',
  standardHeaders: true,
  legacyHeaders: false,
  handler: (req, res) => {
    res.status(429).json({
      error: 'יותר מדי בקשות, אנא האט',
      error_en: 'Too many requests, please slow down'
    });
  }
});

// Speed limiter - gradually slows down responses after threshold
// Complements rate limiting by adding delays before hard limits
export const speedLimiter = slowDown({
  windowMs: 15 * 60 * 1000, // 15 minutes
  delayAfter: 50, // Allow 50 requests per window at full speed
  delayMs: (hits) => hits * 100, // Add 100ms delay per request after threshold
  maxDelayMs: 2000, // Maximum delay of 2 seconds
});

// Stricter limiter for order creation (prevent spam)
// 10 orders per hour per user
export const orderCreationLimiter = rateLimit({
  windowMs: 60 * 60 * 1000, // 1 hour
  max: 10, // 10 order creations per hour
  message: 'יותר מדי הזמנות, אנא המתן / Too many orders, please wait',
  standardHeaders: true,
  legacyHeaders: false,
  // Use user ID as key if authenticated
  keyGenerator: (req) => {
    return req.userId || req.ip;
  },
  handler: (req, res) => {
    res.status(429).json({
      error: 'יותר מדי הזמנות, אנא המתן',
      error_en: 'Too many orders, please wait'
    });
  }
});
