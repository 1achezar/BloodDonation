import {
  callSupabaseRpc,
  checkDistributedRateLimit,
  getClientIp,
  jsonResponse
} from "../_lib/supabase.js";

export async function onRequestPost({ request, env }) {
  const ip = getClientIp(request);
  if (!(await checkDistributedRateLimit(env, `sms:ip:${ip}`, 5, 10 * 60_000))) {
    return jsonResponse({ error: "Too many verification attempts. Try again later." }, 429);
  }

  let body;
  try {
    body = await request.json();
  } catch {
    return jsonResponse({ error: "Invalid JSON body." }, 400);
  }

  const code = String(body?.code || "").trim();
  const phoneLast4 = String(body?.phoneLast4 || "").trim();

  if (!code || !/^[0-9]{4}$/.test(phoneLast4)) {
    return jsonResponse({ ok: false, error: "Valid access code and last 4 phone digits required." }, 400);
  }

  if (!(await checkDistributedRateLimit(env, `sms:code:${code.toUpperCase()}`, 5, 15 * 60_000))) {
    return jsonResponse({ ok: false, error: "Too many verification attempts for this code. Try again later." }, 429);
  }

  try {
    const result = await callSupabaseRpc(env, "enable_sms_alerts", {
      p_code: code,
      p_phone_last4: phoneLast4
    });
    return jsonResponse(result, result.ok ? 200 : 400);
  } catch (err) {
    console.error("sms-opt-in error:", err);
    return jsonResponse({ ok: false, error: "SMS opt-in unavailable." }, 503);
  }
}
