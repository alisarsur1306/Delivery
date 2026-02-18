// Validate promo code and return discount. Used at checkout.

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
  const key = `rl:validate-promo:${id}`;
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
    return new Response(JSON.stringify({ valid: false, error: "Too many attempts" }), {
      status: 429,
      headers: { ...corsHeaders, "Content-Type": "application/json" },
    });
  }
  try {
    const body = (await req.json()) as { code: string; subtotal?: number };
    const code = body.code?.trim()?.toUpperCase();
    if (!code) {
      return new Response(JSON.stringify({ valid: false, error: "Code required" }), {
        status: 200,
        headers: { ...corsHeaders, "Content-Type": "application/json" },
      });
    }
    const supabase = createClient(
      Deno.env.get("SUPABASE_URL")!,
      Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!
    );
    // Note: usage_limit is not enforced here; would require promo_redemptions or order.promo_code_id + count. See docs/E2E_SERVER_VERIFICATION.md
    const { data: promo } = await supabase
      .from("promo_codes")
      .select("id, discount_type, value, valid_until, assigned_user_id, usage_limit")
      .eq("code", code)
      .maybeSingle();
    if (!promo) {
      return new Response(JSON.stringify({ valid: false, error: "Invalid code" }), {
        status: 200,
        headers: { ...corsHeaders, "Content-Type": "application/json" },
      });
    }
    // Referral-earned coupons (assigned_user_id) can only be used by that user
    const assignedUserId = promo.assigned_user_id as string | null;
    if (assignedUserId) {
      const authHeader = req.headers.get("Authorization");
      const token = authHeader?.startsWith("Bearer ") ? authHeader.replace("Bearer ", "").trim() : null;
      if (!token) {
        return new Response(JSON.stringify({ valid: false, error: "Sign in to use this code" }), {
          status: 200,
          headers: { ...corsHeaders, "Content-Type": "application/json" },
        });
      }
      const authClient = createClient(Deno.env.get("SUPABASE_URL")!, Deno.env.get("SUPABASE_ANON_KEY")!);
      const { data: { user } } = await authClient.auth.getUser(token);
      if (user?.id !== assignedUserId) {
        return new Response(JSON.stringify({ valid: false, error: "This code is for another user" }), {
          status: 200,
          headers: { ...corsHeaders, "Content-Type": "application/json" },
        });
      }
    }
    if (promo.valid_until && new Date(promo.valid_until as string) < new Date()) {
      return new Response(JSON.stringify({ valid: false, error: "Code expired" }), {
        status: 200,
        headers: { ...corsHeaders, "Content-Type": "application/json" },
      });
    }
    const usageLimit = (promo.usage_limit as number) ?? 999999;
    if (usageLimit < 999999) {
      const { count } = await supabase
        .from("promo_redemptions")
        .select("id", { count: "exact", head: true })
        .eq("promo_code_id", promo.id);
      if ((count ?? 0) >= usageLimit) {
        return new Response(JSON.stringify({ valid: false, error: "Code limit reached" }), {
          status: 200,
          headers: { ...corsHeaders, "Content-Type": "application/json" },
        });
      }
    }
    // Cap subtotal to prevent discount abuse (max 5000 NIS)
    const rawSubtotal = (body.subtotal as number) ?? 0;
    const subtotal = Math.max(0, Math.min(5000, Number.isFinite(rawSubtotal) ? rawSubtotal : 0));
    let discount = 0;
    if (promo.discount_type === "percent") {
      discount = (subtotal * (promo.value as number)) / 100;
    } else {
      discount = Math.min(subtotal, promo.value as number);
    }
    return new Response(
      JSON.stringify({ valid: true, discount, discountType: promo.discount_type, value: promo.value }),
      { status: 200, headers: { ...corsHeaders, "Content-Type": "application/json" } }
    );
  } catch (e) {
    if (SENTRY_DSN) Sentry.captureException(e);
    return new Response(JSON.stringify({ error: String(e) }), {
      status: 500,
      headers: { ...corsHeaders, "Content-Type": "application/json" },
    });
  }
});
