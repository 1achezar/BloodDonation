import { callSupabaseRpc, jsonResponse, timingSafeEqualStr } from "../_lib/supabase.js";
import { dispatchPendingSms } from "../_lib/twilio.js";

export async function onRequestPost({ request, env }) {
  if (!env.CRON_SECRET) {
    return jsonResponse({ error: "CRON_SECRET not configured." }, 503);
  }

  const authHeader = request.headers.get("Authorization") || "";
  if (!timingSafeEqualStr(authHeader, `Bearer ${env.CRON_SECRET}`)) {
    return jsonResponse({ error: "Unauthorized." }, 401);
  }

  try {
    const queuedCount = await callSupabaseRpc(env, "run_60day_reminders");
    const smsDispatch = await dispatchPendingSms(env, 25);
    return jsonResponse({ ok: true, queuedCount, smsDispatch }, 200);
  } catch (err) {
    console.error("cron-60d error:", err);
    return jsonResponse({ ok: false, error: "Cron job failed." }, 500);
  }
}
