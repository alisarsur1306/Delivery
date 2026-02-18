// Pre-checkout ETA: given restaurantId and delivery address (or lat/lng), returns eta_minutes and delivery_fee.

import "jsr:@supabase/functions-js/edge-runtime.d.ts";
import { createClient } from "https://esm.sh/@supabase/supabase-js@2";
import * as Sentry from "https://esm.sh/@sentry/deno@8.40.0";

const SENTRY_DSN = Deno.env.get("SENTRY_DSN");
if (SENTRY_DSN) {
  Sentry.init({ dsn: SENTRY_DSN, tracesSampleRate: 0.1 });
}

const UPSTASH_URL = Deno.env.get("UPSTASH_REDIS_REST_URL");
const UPSTASH_TOKEN = Deno.env.get("UPSTASH_REDIS_REST_TOKEN");
const RATE_LIMIT_WINDOW = 60;
const RATE_LIMIT_MAX = 30;

async function checkRateLimit(id: string): Promise<boolean> {
  if (!UPSTASH_URL || !UPSTASH_TOKEN) return false;
  const key = `rl:pre-checkout-eta:${id}`;
  try {
    const res = await fetch(`${UPSTASH_URL}/incr/${key}`, {
      headers: { Authorization: `Bearer ${UPSTASH_TOKEN}` },
    });
    const data = (await res.json()) as { result?: number };
    const count = data.result ?? 0;
    if (count === 1) {
      await fetch(`${UPSTASH_URL}/expire/${key}/${RATE_LIMIT_WINDOW}`, {
        headers: { Authorization: `Bearer ${UPSTASH_TOKEN}` },
      });
    }
    return count > RATE_LIMIT_MAX;
  } catch {
    return false;
  }
}

function haversineKm(
  lat1: number,
  lon1: number,
  lat2: number,
  lon2: number
): number {
  const p = Math.PI / 180;
  const a =
    0.5 -
    Math.cos((lat2 - lat1) * p) / 2 +
    (Math.cos(lat1 * p) * Math.cos(lat2 * p) * (1 - Math.cos((lon2 - lon1) * p))) / 2;
  return 12742 * Math.asin(Math.sqrt(a));
}

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
};

Deno.serve(async (req: Request): Promise<Response> => {
  if (req.method === "OPTIONS") {
    return new Response("ok", { status: 200, headers: corsHeaders });
  }
  if (req.method !== "POST") {
    return new Response(JSON.stringify({ error: "Method not allowed" }), {
      status: 405,
      headers: { ...corsHeaders, "Content-Type": "application/json" },
    });
  }
  const clientId = req.headers.get("x-forwarded-for") ?? req.headers.get("x-real-ip") ?? "anon";
  if (await checkRateLimit(clientId)) {
    return new Response(JSON.stringify({ error: "Too many requests" }), {
      status: 429,
      headers: { ...corsHeaders, "Content-Type": "application/json" },
    });
  }
  try {
    const body = (await req.json()) as {
      restaurantId: string;
      deliveryAddress?: string;
      lat?: number;
      lng?: number;
      customerId?: string;
    };
    const { restaurantId, lat, lng, customerId } = body;
    if (!restaurantId) {
      return new Response(JSON.stringify({ error: "restaurantId required" }), {
        status: 400,
        headers: { ...corsHeaders, "Content-Type": "application/json" },
      });
    }
    const supabase = createClient(
      Deno.env.get("SUPABASE_URL")!,
      Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!
    );
    const { data: restaurant } = await supabase
      .from("restaurants")
      .select("lat, lng, prep_speed_minutes, delivery_radius_km")
      .eq("id", restaurantId)
      .single();
    if (!restaurant) {
      return new Response(JSON.stringify({ error: "Restaurant not found" }), {
        status: 404,
        headers: { ...corsHeaders, "Content-Type": "application/json" },
      });
    }
    const prepMinutes = restaurant.prep_speed_minutes ?? 30;
    const rLat = restaurant.lat as number | null;
    const rLng = restaurant.lng as number | null;
    let deliveryMinutes = 25;
    const distanceKm =
      rLat != null && rLng != null && typeof lat === "number" && typeof lng === "number"
        ? haversineKm(rLat, rLng, lat, lng)
        : 5;

    const mapsKey = Deno.env.get("GOOGLE_MAPS_API_KEY");
    if (
      mapsKey &&
      rLat != null &&
      rLng != null &&
      typeof lat === "number" &&
      typeof lng === "number"
    ) {
      try {
        const url =
          `https://maps.googleapis.com/maps/api/directions/json?origin=${rLat},${rLng}&destination=${lat},${lng}&key=${mapsKey}`;
        const dirRes = await fetch(url);
        const dirData = (await dirRes.json()) as {
          routes?: Array<{ legs?: Array<{ duration?: { value: number } }> }>;
        };
        const durationSec = dirData.routes?.[0]?.legs?.[0]?.duration?.value;
        if (typeof durationSec === "number" && durationSec > 0) {
          deliveryMinutes = Math.ceil(durationSec / 60);
        }
      } catch (_) {
        deliveryMinutes = Math.max(10, Math.min(45, Math.ceil(distanceKm * 3)));
      }
    } else {
      deliveryMinutes = Math.max(10, Math.min(45, Math.ceil(distanceKm * 3)));
    }

    const etaMinutes = prepMinutes + deliveryMinutes;
    const baseFee = 10;
    const perKm = 2;
    let deliveryFee = Math.round((baseFee + distanceKm * perKm) * 100) / 100;
    // Only apply subscription discount when JWT is provided and customerId matches (prevents free-delivery abuse)
    let verifiedCustomerId: string | null = null;
    const authHeader = req.headers.get("Authorization");
    const token = authHeader?.startsWith("Bearer ") ? authHeader.replace("Bearer ", "").trim() : null;
    if (token && customerId) {
      const authClient = createClient(Deno.env.get("SUPABASE_URL")!, Deno.env.get("SUPABASE_ANON_KEY")!);
      const { data: { user } } = await authClient.auth.getUser(token);
      if (user?.id === customerId) verifiedCustomerId = user.id;
    }
    if (verifiedCustomerId) {
      const { data: sub } = await supabase
        .from("subscriptions")
        .select("id")
        .eq("user_id", verifiedCustomerId)
        .gt("valid_until", new Date().toISOString())
        .maybeSingle();
      if (sub) deliveryFee = 0;
    }

    try {
      await supabase.from("eta_snapshots").insert({
        restaurant_id: restaurantId,
        snapshot_type: "pre_checkout",
        eta_minutes: etaMinutes,
        prep_minutes: prepMinutes,
        travel_minutes: deliveryMinutes,
        delivery_fee: deliveryFee,
        from_lat: rLat ?? undefined,
        from_lng: rLng ?? undefined,
        to_lat: typeof lat === "number" ? lat : undefined,
        to_lng: typeof lng === "number" ? lng : undefined,
      });
    } catch (insertErr) {
      if (SENTRY_DSN) Sentry.captureException(insertErr);
      // Don't fail the request: still return ETA and fee so the client can complete checkout
    }

    return new Response(
      JSON.stringify({ etaMinutes, deliveryFee }),
      {
        status: 200,
        headers: { ...corsHeaders, "Content-Type": "application/json" },
      }
    );
  } catch (e) {
    if (SENTRY_DSN) Sentry.captureException(e);
    return new Response(JSON.stringify({ error: String(e) }), {
      status: 500,
      headers: { ...corsHeaders, "Content-Type": "application/json" },
    });
  }
});
