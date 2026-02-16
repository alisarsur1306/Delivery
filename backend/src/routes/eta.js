/**
 * ETA API – Backend route for advanced ETA (optional).
 * Uses Supabase JWT; can integrate Maps API and logging here.
 */
import { Router } from 'express';
import { supabaseAuthMiddleware, attachProfileRole } from '../middleware/supabaseAuth.js';
import { createClient } from '@supabase/supabase-js';

const router = Router();
const SUPABASE_URL = process.env.SUPABASE_URL;
const SUPABASE_SERVICE_ROLE_KEY = process.env.SUPABASE_SERVICE_ROLE_KEY;

function haversineKm(lat1, lon1, lat2, lon2) {
  const p = Math.PI / 180;
  const a =
    0.5 -
    Math.cos((lat2 - lat1) * p) / 2 +
    (Math.cos(lat1 * p) * Math.cos(lat2 * p) * (1 - Math.cos((lon2 - lon1) * p))) / 2;
  return 12742 * Math.asin(Math.sqrt(a));
}

router.all('/pre-checkout', (req, res, next) => {
  if (req.method !== 'POST') {
    return res.status(405).json({ error: 'Method Not Allowed', message: 'Use POST with body: restaurantId, lat?, lng?. Send Authorization: Bearer <token>.' });
  }
  next();
});
router.post('/pre-checkout', supabaseAuthMiddleware, attachProfileRole, async (req, res) => {
  try {
    const body = req.body;
    const { restaurantId, lat, lng } = body;
    if (!restaurantId) {
      return res.status(400).json({ error: 'restaurantId required' });
    }
    if (!SUPABASE_URL || !SUPABASE_SERVICE_ROLE_KEY) {
      return res.status(503).json({ error: 'Backend not configured for ETA' });
    }
    const supabase = createClient(SUPABASE_URL, SUPABASE_SERVICE_ROLE_KEY);
    const { data: restaurant } = await supabase
      .from('restaurants')
      .select('lat, lng, prep_speed_minutes, delivery_radius_km')
      .eq('id', restaurantId)
      .single();
    if (!restaurant) {
      return res.status(404).json({ error: 'Restaurant not found' });
    }
    const prep = restaurant.prep_speed_minutes ?? 30;
    let travelMinutes = 25;
    if (lat != null && lng != null && restaurant.lat != null && restaurant.lng != null) {
      const km = haversineKm(restaurant.lat, restaurant.lng, lat, lng);
      travelMinutes = Math.max(10, Math.min(45, Math.round(km * 3)));
    }
    const etaMinutes = prep + travelMinutes;
    let deliveryFee = 15;
    const userId = req.userId;
    if (userId) {
      const { data: sub } = await supabase
        .from('subscriptions')
        .select('id')
        .eq('user_id', userId)
        .gt('valid_until', new Date().toISOString())
        .maybeSingle();
      if (sub) deliveryFee = 0;
    }
    return res.json({ etaMinutes, deliveryFee });
  } catch (e) {
    return res.status(500).json({ error: String(e.message) });
  }
});

export default router;
