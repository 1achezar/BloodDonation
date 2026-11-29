import {
  callSupabaseRpc,
  checkDistributedRateLimit,
  getClientIp,
  jsonResponse,
  verifyTurnstileIfConfigured
} from "../_lib/supabase.js";

export async function onRequestPost({ request, env }) {
  const ip = getClientIp(request);
  if (!(await checkDistributedRateLimit(env, `check:${ip}`, 15, 60_000))) {
    return jsonResponse({ error: "Too many lookup attempts. Please wait a minute." }, 429);
  }

  let body;
  try {
    body = await request.json();
  } catch {
    return jsonResponse({ error: "Invalid JSON body." }, 400);
  }

  const code = String(body?.code || "").trim();
  if (!code || code.length > 32) {
    return jsonResponse({ error: "Invalid access code." }, 400);
  }

  const turnstileOk = await verifyTurnstileIfConfigured(env, body?.turnstileToken, ip);
  if (!turnstileOk) {
    return jsonResponse({ error: "Bot verification failed." }, 403);
  }

  try {
    const data = await callSupabaseRpc(env, "check_donation_by_code", { p_code: code });
    return jsonResponse(data, 200);
  } catch (err) {
    console.error("check error:", err);
    return jsonResponse({ error: "Lookup service unavailable." }, 503);
  }
}
