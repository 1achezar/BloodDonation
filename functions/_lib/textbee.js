import { callSupabaseRpc } from "./supabase.js";

const TEXTBEE_ENDPOINT = "https://api.textbee.dev/api/v1/gateway/send-sms";

export async function sendViaTextBee(env, recipient, message) {
  const dryRun = env.SMS_DRY_RUN !== "false";
  if (dryRun || !env.TEXTBEE_API_KEY) {
    return {
      dryRun: true,
      recipient,
      reason: !env.TEXTBEE_API_KEY ? "TEXTBEE_API_KEY not configured" : "SMS_DRY_RUN=true"
    };
  }

  const payload = {
    recipients: [recipient],
    message
  };
  if (env.TEXTBEE_DEVICE_ID) {
    payload.deviceId = env.TEXTBEE_DEVICE_ID.trim();
  }

  const res = await fetch(TEXTBEE_ENDPOINT, {
    method: "POST",
    headers: {
      "x-api-key": env.TEXTBEE_API_KEY.trim(),
      "Content-Type": "application/json"
    },
    body: JSON.stringify(payload)
  });

  if (!res.ok) {
    const errText = await res.text();
    throw new Error(`TextBee HTTP ${res.status}: ${errText}`);
  }

  return res.json().catch(() => ({ ok: true }));
}

export async function dispatchPendingSms(env, limit = 10) {
  const dryRun = env.SMS_DRY_RUN !== "false";
  if (!env.TEXTBEE_API_KEY && !dryRun) {
    return { sent: 0, failed: 0, dryRun: true, skipped: "TEXTBEE_API_KEY not configured" };
  }

  const rows = await callSupabaseRpc(env, "claim_pending_sms", { p_limit: limit });
  if (!Array.isArray(rows) || rows.length === 0) {
    return { sent: 0, failed: 0, dryRun, items: [] };
  }

  let sent = 0;
  let failed = 0;
  const items = [];

  for (const row of rows) {
    try {
      const delivery = await sendViaTextBee(env, row.phone, row.message);
      if (delivery.dryRun) {
        // Return row to Pending in dry-run so real delivery can still run later
        await callSupabaseRpc(env, "mark_sms_status", {
          p_id: row.id,
          p_status: "Pending",
          p_error: delivery.reason
        });
        items.push({ id: row.id, status: "DryRun", reason: delivery.reason });
      } else {
        await callSupabaseRpc(env, "mark_sms_status", {
          p_id: row.id,
          p_status: "Sent",
          p_error: null
        });
        sent += 1;
        items.push({ id: row.id, status: "Sent" });
      }
    } catch (err) {
      failed += 1;
      await callSupabaseRpc(env, "mark_sms_status", {
        p_id: row.id,
        p_status: "Failed",
        p_error: err.message
      });
      items.push({ id: row.id, status: "Failed", error: err.message });
    }
  }

  return { sent, failed, dryRun, items };
}
