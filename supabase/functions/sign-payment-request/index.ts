// Hyp payment flow – Step 1: Sign Request (framework only).
// Full implementation requires Hyp API keys and signing. Do not process real payments without them.
// See docs/PAYMENTS_HYP_ITA.md for the full 4-step flow.

import "jsr:@supabase/functions-js/edge-runtime.d.ts";
import { createClient } from "https://esm.sh/@supabase/supabase-js@2";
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

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
};

function escapeXml(s: string): string {
  return s
    .replace(/&/g, "&amp;")
    .replace(/</g, "&lt;")
    .replace(/>/g, "&gt;")
    .replace(/"/g, "&quot;")
    .replace(/'/g, "&apos;");
}

function parseMpiHostedPageUrl(xml: string): string | null {
  const m = xml.match(/<mpiHostedPageUrl>\s*([^<]+)\s*<\/mpiHostedPageUrl>/i);
  return m ? m[1].trim() : null;
}

function parseResultCode(xml: string): string | null {
  const m = xml.match(/<result>(\d{3})<\/result>/);
  return m ? m[1] : null;
}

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
    // Require JWT: verify customer is authenticated and matches customerId (prevents payment fraud)
    const authHeader = req.headers.get("Authorization");
    if (!authHeader?.startsWith("Bearer ")) {
      return new Response(
        JSON.stringify({ error: "Missing or invalid authorization" }),
        { status: 401, headers: { ...corsHeaders, "Content-Type": "application/json" } }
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
        { status: 401, headers: { ...corsHeaders, "Content-Type": "application/json" } }
      );
    }
    const body = (await req.json()) as SignPaymentRequestBody;
    const { amount, orderId, customerId } = body;
    if (amount == null || !orderId || !customerId) {
      return new Response(
        JSON.stringify({ error: "Missing amount, orderId or customerId" }),
        { status: 400, headers: { ...corsHeaders, "Content-Type": "application/json" } }
      );
    }
    if (user.id !== customerId) {
      return new Response(
        JSON.stringify({ error: "Forbidden: customerId does not match authenticated user" }),
        { status: 403, headers: { ...corsHeaders, "Content-Type": "application/json" } }
      );
    }

    const hypUrl = Deno.env.get("HYP_API_URL");
    const hypUser = Deno.env.get("HYP_USER");
    const hypPassword = Deno.env.get("HYP_PASSWORD");
    const hypTerminal = Deno.env.get("HYP_TERMINAL_NUMBER");
    const hypMid = Deno.env.get("HYP_MID");
    const baseRedirect = Deno.env.get("HYP_REDIRECT_BASE_URL") ?? "https://delivery.example.com";

    if (hypUrl && hypUser && hypPassword && hypTerminal && hypMid) {
      const totalAgorot = Math.round(amount * 100);
      const uniqueId = orderId;
      const successUrl = `${baseRedirect}/payment/success?orderId=${encodeURIComponent(orderId)}`;
      const errorUrl = `${baseRedirect}/payment/error?orderId=${encodeURIComponent(orderId)}`;
      const cancelUrl = `${baseRedirect}/payment/cancel?orderId=${encodeURIComponent(orderId)}`;

      const xml = `<?xml version="1.0"?>
<ashrait>
  <request>
    <version>2000</version>
    <language>HEB</language>
    <command>doDeal</command>
    <doDeal>
      <terminalNumber>${escapeXml(hypTerminal)}</terminalNumber>
      <cardNo>CGMPI</cardNo>
      <total>${totalAgorot}</total>
      <transactionType>Debit</transactionType>
      <creditType>RegularCredit</creditType>
      <currency>ILS</currency>
      <transactionCode>Internet</transactionCode>
      <validation>TxnSetup</validation>
      <mid>${escapeXml(hypMid)}</mid>
      <uniqueid>${escapeXml(uniqueId)}</uniqueid>
      <mpiValidation>AutoComm</mpiValidation>
      <successUrl>${escapeXml(successUrl)}</successUrl>
      <errorUrl>${escapeXml(errorUrl)}</errorUrl>
      <cancelUrl>${escapeXml(cancelUrl)}</cancelUrl>
    </doDeal>
  </request>
</ashrait>`;

      const relayUrl = hypUrl.replace(/\/$/, "") + "/xpo/Relay";
      const body = new URLSearchParams({
        user: hypUser,
        password: hypPassword,
        int_in: xml,
      });

      const hypRes = await fetch(relayUrl, {
        method: "POST",
        headers: { "Content-Type": "application/x-www-form-urlencoded" },
        body: body.toString(),
      });
      const text = await hypRes.text();
      const paymentUrl = parseMpiHostedPageUrl(text);
      const resultCode = parseResultCode(text);

      if (resultCode === "000" && paymentUrl) {
        return new Response(
          JSON.stringify({ paymentUrl, transactionToken: undefined } as SignPaymentRequestResponse),
          { status: 200, headers: { ...corsHeaders, "Content-Type": "application/json" } }
        );
      }
      return new Response(
        JSON.stringify({ error: "Hyp payment page request failed", details: text.slice(0, 500) }),
        { status: 502, headers: { ...corsHeaders, "Content-Type": "application/json" } }
      );
    }

    const response: SignPaymentRequestResponse = {
      paymentUrl: "https://docs.delivery.example/hyp-placeholder",
      transactionToken: undefined,
    };
    return new Response(JSON.stringify(response), {
      status: 200,
      headers: { ...corsHeaders, "Content-Type": "application/json" },
    });
  } catch (e) {
    if (SENTRY_DSN) Sentry.captureException(e);
    return new Response(
      JSON.stringify({ error: String(e) }),
      { status: 500, headers: { ...corsHeaders, "Content-Type": "application/json" } }
    );
  }
});
