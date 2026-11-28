import { callSupabaseRpc } from "./supabase.js";

function getTwilioAuth(env) {
  const accountSid = env.TWILIO_ACCOUNT_SID?.trim();
  const fromNumber = env.TWILIO_FROM_NUMBER?.trim();
  const apiKeySid = env.TWILIO_API_KEY_SID?.trim();
  const apiKeySecret = env.TWILIO_API_KEY_SECRET?.trim();
  const authToken = env.TWILIO_AUTH_TOKEN?.trim();

  if (Boolean(apiKeySid) !== Boolean(apiKeySecret)) {
    throw new Error("Both TWILIO_API_KEY_SID and TWILIO_API_KEY_SECRET must be configured.");
  }

  if (!accountSid || !fromNumber) return null;
  if (apiKeySid && apiKeySecret) return { accountSid, fromNumber, username: apiKeySid, password: apiKeySecret };
  if (authToken) return { accountSid, fromNumber, username: accountSid, password: authToken };
  return null;
}

export async function sendViaTwilio(env, recipient, message) {
  const dryRun = env.SMS_DRY_RUN !== "false";
  const credentials = getTwilioAuth(env);

  if (dryRun || !credentials) {
    return {
      dryRun: true,
      recipient,
      reason: dryRun ? "SMS_DRY_RUN=true" : "Twilio credentials not configured"
    };
  }

  const endpoint = `https://api.twilio.com/2010-04-01/Accounts/${encodeURIComponent(credentials.accountSid)}/Messages.json`;
  const auth = btoa(`${credentials.username}:${credentials.password}`);

  const res = await fetch(endpoint, {
    method: "POST",
    headers: {
      Authorization: `Basic ${auth}`,
      "Content-Type": "application/x-www-form-urlencoded"
    },
    body: new URLSearchParams({
      To: recipient,
      From: credentials.fromNumber,
      Body: message
    })
  });

  if (!res.ok) {
    const errText = await res.text();
    throw new Error(`Twilio HTTP ${res.status}: ${errText}`);
  }

  return res.json().catch(() => ({ ok: true }));
}

export async function dispatchPendingSms(env, limit = 10) {
  const dryRun = env.SMS_DRY_RUN !== "false";
  const hasCreds = Boolean(getTwilioAuth(env));

  if (!hasCreds && !dryRun) {
    return { sent: 0, failed: 0, dryRun: true, skipped: "Twilio credentials not configured" };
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
      const delivery = await sendViaTwilio(env, row.phone, row.message);
      if (delivery.dryRun) {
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
