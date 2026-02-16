// Hyp payment flow – Step 1: Sign Request (framework only).
// Full implementation requires Hyp API keys and signing. Do not process real payments without them.
// See docs/PAYMENTS_HYP_ITA.md for the full 4-step flow.

import "jsr:@supabase/functions-js/edge_runtime.d.ts";
import * as Sentry from "https://esm.sh/@sentry/deno@8.40.0";

const SENTRY_DSN = Deno.env.get("SENTRY_DSN");
if (SENTRY_DSN) {
  Sentry.init({ dsn: SENTRY_DSN, tracesSampleRate: 0.1 });
}

// Rate limit: Upstash Redis REST API. If env not set, no rate limiting.
const UPSTASH_URL = Deno.env.get("UPSTASH_REDIS_REST_URL");
const UPSTASH_TOKEN = Deno.env.get("UPSTASH_REDIS_REST_TOKEN");
const RATE_LIMIT_WINDOW = 60;
const RATE_LIMIT_MAX = 10;

async function checkRateLimit(id: string): Promise<boolean> {
  if (!UPSTASH_URL || !UPSTASH_TOKEN) return false;
  const key = `rl:sign-payment:${id}`;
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

export interface SignPaymentRequestBody {
  amount: number;
  orderId: string;
  customerId: string;
}

export interface SignPaymentRequestResponse {
  paymentUrl: string;
  transactionToken?: string;
}

Deno.serve(async (req: Request): Promise<Response> => {
  if (req.method === "OPTIONS") {
    return new Response(null, { headers: { "Access-Control-Allow-Origin": "*" } });
  }
  if (req.method !== "POST") {
    return new Response(JSON.stringify({ error: "Method not allowed" }), {
      status: 405,
      headers: { "Content-Type": "application/json" },
    });
  }
  const clientId = req.headers.get("x-forwarded-for") ?? req.headers.get("x-real-ip") ?? "anon";
  if (await checkRateLimit(clientId)) {
    return new Response(JSON.stringify({ error: "Too many requests" }), {
      status: 429,
      headers: { "Content-Type": "application/json" },
    });
  }
  try {
    // Require JWT: verify customer is authenticated and matches customerId (prevents payment fraud)
    const authHeader = req.headers.get("Authorization");
    if (!authHeader?.startsWith("Bearer ")) {
      return new Response(
        JSON.stringify({ error: "Missing or invalid authorization" }),
        { status: 401, headers: { "Content-Type": "application/json", "Access-Control-Allow-Origin": "*" } }
      );
    }
    const token = authHeader.replace("Bearer ", "").trim();
    const supabaseAuth = createClient(
      Deno.env.get("SUPABASE_URL")!,
      Deno.env.get("SUPABASE_ANON_KEY")!
    );
    const { data: { user }, error: authError } = await supabaseAuth.auth.getUser(token);
    if (authError || !user) {
      return new Response(
        JSON.stringify({ error: "Unauthorized" }),
        { status: 401, headers: { "Content-Type": "application/json", "Access-Control-Allow-Origin": "*" } }
      );
    }
    const body = (await req.json()) as SignPaymentRequestBody;
    const { amount, orderId, customerId } = body;
    if (amount == null || !orderId || !customerId) {
      return new Response(
        JSON.stringify({ error: "Missing amount, orderId or customerId" }),
        { status: 400, headers: { "Content-Type": "application/json" } }
      );
    }
    if (user.id !== customerId) {
      return new Response(
        JSON.stringify({ error: "Forbidden: customerId does not match authenticated user" }),
        { status: 403, headers: { "Content-Type": "application/json", "Access-Control-Allow-Origin": "*" } }
      );
    }
    // TODO: Call Hyp API to create signed payload and get Hosted Page URL.
    // Placeholder response until Hyp credentials are configured:
    const response: SignPaymentRequestResponse = {
      paymentUrl: "https://docs.delivery.example/hyp-placeholder",
      transactionToken: undefined,
    };
    return new Response(JSON.stringify(response), {
      status: 200,
      headers: {
        "Content-Type": "application/json",
        "Access-Control-Allow-Origin": "*",
      },
    });
  } catch (e) {
    if (SENTRY_DSN) Sentry.captureException(e);
    return new Response(
      JSON.stringify({ error: String(e) }),
      { status: 500, headers: { "Content-Type": "application/json" } }
    );
  }
});
