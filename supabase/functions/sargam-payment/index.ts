import { createClient } from "npm:@supabase/supabase-js@2";

const cors = {
  "Access-Control-Allow-Origin": "https://sargamstudio.github.io",
  "Access-Control-Allow-Headers": "authorization, apikey, content-type, x-client-info",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
  "Content-Type": "application/json",
};
const reply = (body: unknown, status = 200) =>
  new Response(JSON.stringify(body), { status, headers: cors });

const coinPacks: Record<number, { code: string; coins: number }> = {
  100: { code: "coins_100", coins: 100 },
  500: { code: "coins_500", coins: 550 },
  1000: { code: "coins_1000", coins: 1200 },
};
const vipPacks: Record<number, { code: string; level: number }> = {
  199: { code: "vip_1_30d", level: 1 },
  499: { code: "vip_2_30d", level: 2 },
  999: { code: "vip_3_30d", level: 3 },
  1999: { code: "vip_4_30d", level: 4 },
};
function hex(bytes: ArrayBuffer) {
  return [...new Uint8Array(bytes)].map((b) => b.toString(16).padStart(2, "0")).join("");
}
function equal(a: string, b: string) {
  if (a.length !== b.length) return false;
  let diff = 0;
  for (let i = 0; i < a.length; i++) diff |= a.charCodeAt(i) ^ b.charCodeAt(i);
  return diff === 0;
}

Deno.serve(async (req: Request) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: cors });
  if (req.method !== "POST") return reply({ error: "Method not allowed" }, 405);

  const supabaseUrl = Deno.env.get("SUPABASE_URL") ?? "";
  const serviceKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY") ?? "";
  const anonKey = Deno.env.get("SUPABASE_ANON_KEY") ?? "";
  const keyId = Deno.env.get("RAZORPAY_KEY_ID") ?? "";
  const keySecret = Deno.env.get("RAZORPAY_KEY_SECRET") ?? "";
  if (!supabaseUrl || !serviceKey || !anonKey) return reply({ error: "Backend configuration is incomplete" }, 500);
  if (!keyId || !keySecret) return reply({ error: "Razorpay is not configured. Add RAZORPAY_KEY_ID and RAZORPAY_KEY_SECRET to Supabase secrets." }, 503);

  const auth = req.headers.get("Authorization") ?? "";
  const token = auth.startsWith("Bearer ") ? auth.slice(7) : "";
  if (!token) return reply({ error: "Sign in required" }, 401);
  const admin = createClient(supabaseUrl, serviceKey, { auth: { autoRefreshToken: false, persistSession: false } });
  const { data: authData, error: authError } = await admin.auth.getUser(token);
  const user = authData.user;
  if (authError || !user) return reply({ error: "Invalid or expired session" }, 401);

  let body: Record<string, unknown>;
  try { body = await req.json(); } catch { return reply({ error: "Invalid JSON body" }, 400); }
  const action = String(body.action ?? "");
  const razorpayAuth = "Basic " + btoa(keyId + ":" + keySecret);

  if (action === "create_order") {
    const amount = Number(body.amount_rupees);
    const productType = String(body.product_type ?? "");
    const coinPack = productType === "coins" ? coinPacks[amount] : undefined;
    const vipPack = productType === "vip" ? vipPacks[amount] : undefined;
    if (!coinPack && !vipPack) return reply({ error: "Invalid recharge or VIP pack" }, 400);
    const insert = {
      user_id: user.id, product_type: productType,
      product_code: coinPack?.code ?? vipPack!.code,
      amount_paise: amount * 100, coins: coinPack?.coins ?? 0,
      vip_level: vipPack?.level ?? 0, duration_days: vipPack ? 30 : 0,
      status: "pending", payment_provider: "razorpay",
    };
    const { data: orderRow, error: insertError } = await admin
      .from("sargam_payment_orders").insert(insert).select("id").single();
    if (insertError || !orderRow) return reply({ error: "Could not create payment record" }, 500);
    try {
      const response = await fetch("https://api.razorpay.com/v1/orders", {
        method: "POST",
        headers: { Authorization: razorpayAuth, "Content-Type": "application/json" },
        body: JSON.stringify({
          amount: amount * 100, currency: "INR", receipt: "ss_" + orderRow.id,
          notes: { user_id: user.id, payment_order_id: orderRow.id, product_type: productType },
        }),
      });
      const providerOrder = await response.json();
      if (!response.ok || !providerOrder.id) throw new Error("Razorpay order creation failed");
      const { error: saveError } = await admin.from("sargam_payment_orders")
        .update({ provider_order_id: providerOrder.id }).eq("id", orderRow.id);
      if (saveError) throw new Error("Could not save payment order reference");
      return reply({
        success: true, transaction_id: orderRow.id, order_id: providerOrder.id,
        amount: amount * 100, currency: "INR", key_id: keyId,
        product_type: productType, coins: coinPack?.coins ?? 0,
        vip_level: vipPack?.level ?? 0, receipt: "ss_" + orderRow.id,
      });
    } catch (error) {
      await admin.from("sargam_payment_orders").update({ status: "failed" }).eq("id", orderRow.id);
      return reply({ error: error instanceof Error ? error.message : "Payment order failed" }, 502);
    }
  }

  if (action === "verify_payment") {
    const transactionId = String(body.transaction_id ?? "");
    const orderId = String(body.razorpay_order_id ?? "");
    const paymentId = String(body.razorpay_payment_id ?? "");
    const signature = String(body.razorpay_signature ?? "");
    if (!transactionId || !orderId || !paymentId || !signature) return reply({ error: "Payment verification fields are missing" }, 400);
    const { data: row, error: rowError } = await admin.from("sargam_payment_orders")
      .select("id,user_id,amount_paise,status,provider_order_id,product_type,coins,vip_level")
      .eq("id", transactionId).eq("user_id", user.id).maybeSingle();
    if (rowError || !row || row.provider_order_id !== orderId) return reply({ error: "Payment order not found" }, 404);

    const hmac = await crypto.subtle.importKey("raw", new TextEncoder().encode(keySecret),
      { name: "HMAC", hash: "SHA-256" }, false, ["sign"]);
    const expected = hex(await crypto.subtle.sign("HMAC", hmac,
      new TextEncoder().encode(orderId + "|" + paymentId)));
    if (!equal(expected, signature.toLowerCase())) return reply({ error: "Invalid Razorpay signature. No wallet credit was made." }, 400);

    const paymentResponse = await fetch("https://api.razorpay.com/v1/payments/" + encodeURIComponent(paymentId), {
      headers: { Authorization: razorpayAuth },
    });
    const payment = await paymentResponse.json();
    if (!paymentResponse.ok || payment.order_id !== orderId || payment.status !== "captured" ||
      Number(payment.amount) !== Number(row.amount_paise) || payment.currency !== "INR") {
      return reply({ error: "Payment is not captured yet. Wallet was not credited." }, 409);
    }

    const { data: fulfilled, error: fulfillError } = await admin.rpc("fulfill_sargam_payment", {
      p_order_id: transactionId, p_user_id: user.id,
      p_provider_order_id: orderId, p_provider_payment_id: paymentId,
    });
    if (fulfillError || fulfilled !== true) return reply({
      error: "Payment captured but activation needs support review. Save payment ID: " + paymentId,
    }, 500);
    return reply({
      success: true, transaction_id: transactionId, receipt: paymentId,
      product_type: row.product_type, coins_added: Number(row.coins),
      vip_level_activated: Number(row.vip_level),
    });
  }

  return reply({ error: "Unknown action" }, 400);
});
