// Delivery ETA (live): given orderId, returns current ETA from courier location or order.eta_minutes.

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
  const key = `rl:delivery-eta:${id}`;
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
    const body = (await req.json()) as { orderId: string };
    const { orderId } = body;
    if (!orderId) {
      return new Response(JSON.stringify({ error: "orderId required" }), {
        status: 400,
        headers: { ...corsHeaders, "Content-Type": "application/json" },
      });
    }
    const supabase = createClient(
      Deno.env.get("SUPABASE_URL")!,
      Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!
    );
    const { data: order } = await supabase
      .from("orders")
      .select("eta_minutes, delivery_address, restaurant_id")
      .eq("id", orderId)
      .single();
    const { data: loc } = await supabase
      .from("courier_locations")
      .select("lat, lng, updated_at")
      .eq("order_id", orderId)
      .maybeSingle();
    let etaMinutes: number | null = order?.eta_minutes ?? null;

    const mapsKey = Deno.env.get("GOOGLE_MAPS_API_KEY");
    const deliveryAddress = order?.delivery_address as string | null;
    let originLat = loc?.lat as number | null;
    let originLng = loc?.lng as number | null;
    if (originLat == null || originLng == null) {
      const restId = order?.restaurant_id as string | null;
      if (restId) {
        const { data: rest } = await supabase
          .from("restaurants")
          .select("lat, lng")
          .eq("id", restId)
          .single();
        originLat = rest?.lat as number | null;
        originLng = rest?.lng as number | null;
      }
    }

    if (mapsKey && deliveryAddress && originLat != null && originLng != null) {
      try {
        const dest = encodeURIComponent(deliveryAddress);
        const origin = `${originLat},${originLng}`;
        const url = `https://maps.googleapis.com/maps/api/directions/json?origin=${origin}&destination=${dest}&key=${mapsKey}`;
        const dirRes = await fetch(url);
        const dirData = (await dirRes.json()) as {
          routes?: Array<{ legs?: Array<{ duration?: { value: number } }> }>;
        };
        const durationSec = dirData.routes?.[0]?.legs?.[0]?.duration?.value;
        if (typeof durationSec === "number" && durationSec > 0) {
          etaMinutes = Math.max(5, Math.ceil(durationSec / 60));
        }
      } catch (_) {
        if (loc && etaMinutes != null) {
          const updated = new Date(loc.updated_at as string).getTime();
          const ageMinutes = (Date.now() - updated) / 60000;
          if (ageMinutes < 30) {
            etaMinutes = Math.max(5, Math.round(etaMinutes - ageMinutes));
          }
        }
      }
    } else if (loc && etaMinutes != null) {
      const updated = new Date(loc.updated_at as string).getTime();
      const ageMinutes = (Date.now() - updated) / 60000;
      if (ageMinutes < 30) {
        etaMinutes = Math.max(5, Math.round(etaMinutes - ageMinutes));
      }
    }
    return new Response(
      JSON.stringify({ etaMinutes, courierLocation: loc ?? null }),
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
