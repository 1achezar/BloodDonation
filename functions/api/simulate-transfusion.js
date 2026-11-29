import {
  callSupabaseRpc,
  checkDistributedRateLimit,
  getClientIp,
  jsonResponse
} from "../_lib/supabase.js";
import { dispatchPendingSms } from "../_lib/twilio.js";

export async function onRequestPost({ request, env }) {
  if (env.ENABLE_DEMO_SIMULATION !== "true") {
    return jsonResponse({ ok: false, error: "Demo simulation is disabled in production." }, 403);
  }

  const ip = getClientIp(request);
  if (!(await checkDistributedRateLimit(env, `sim:${ip}`, 10, 60_000))) {
    return jsonResponse({ ok: false, error: "Rate limit exceeded." }, 429);
  }

  let body;
  try {
    body = await request.json();
  } catch {
    return jsonResponse({ ok: false, error: "Invalid JSON body." }, 400);
  }

  const code = String(body?.code || "").trim();
  const componentId = Number(body?.componentId);
  if (!code || !Number.isInteger(componentId) || componentId <= 0) {
    return jsonResponse({ ok: false, error: "Invalid component simulation payload." }, 400);
  }

  try {
    const result = await callSupabaseRpc(env, "simulate_component_transfusion", {
      p_code: code,
      p_component_id: componentId
    });
    const smsDispatch = result?.smsQueued ? await dispatchPendingSms(env, 5) : null;
    return jsonResponse({ ...result, smsDispatch }, result.ok ? 200 : 400);
  } catch (err) {
    console.error("simulate-transfusion error:", err);
    return jsonResponse({ ok: false, error: "Simulation unavailable." }, 503);
  }
}
