// Shared Cloudflare Pages Function helpers for calling Supabase RPCs securely

const rateBuckets = new Map();

export function jsonResponse(data, status = 200) {
  return new Response(JSON.stringify(data), {
    status,
    headers: {
      "Content-Type": "application/json; charset=utf-8",
      "Cache-Control": "no-store"
    }
  });
}

export function getClientIp(request) {
  return request.headers.get("CF-Connecting-IP") || "unknown";
}

export function checkRateLimit(key, maxRequests, windowMs) {
  const now = Date.now();
  if (rateBuckets.size > 500) {
    for (const [k, v] of rateBuckets) {
      if (now > v.resetAt) rateBuckets.delete(k);
    }
  }
  const entry = rateBuckets.get(key);
  if (!entry || now > entry.resetAt) {
    rateBuckets.set(key, { count: 1, resetAt: now + windowMs });
    return true;
  }
  if (entry.count >= maxRequests) {
    return false;
  }
  entry.count += 1;
  return true;
}

export function timingSafeEqualStr(a, b) {
  const enc = new TextEncoder();
  const bufA = enc.encode(String(a ?? ""));
  const bufB = enc.encode(String(b ?? ""));
  if (bufA.byteLength !== bufB.byteLength) return false;
  let diff = 0;
  for (let i = 0; i < bufA.byteLength; i++) {
    diff |= bufA[i] ^ bufB[i];
  }
  return diff === 0;
}

export async function verifyTurnstileIfConfigured(env, token, ip) {
  if (!env.TURNSTILE_SECRET_KEY) return true;
  if (!token) return false;

  const res = await fetch("https://challenges.cloudflare.com/turnstile/v0/siteverify", {
    method: "POST",
    headers: { "Content-Type": "application/x-www-form-urlencoded" },
    body: new URLSearchParams({
      secret: env.TURNSTILE_SECRET_KEY,
      response: token,
      remoteip: ip
    })
  });
  const outcome = await res.json();
  return Boolean(outcome?.success);
}

export async function callSupabaseRpc(env, rpcName, payload = {}) {
  if (!env.SUPABASE_URL || !env.SUPABASE_SERVICE_ROLE_KEY) {
    throw new Error("Supabase environment variables are not configured.");
  }

  const baseUrl = env.SUPABASE_URL.replace(/\/+$/, "");
  const key = env.SUPABASE_SERVICE_ROLE_KEY.trim();
  const headers = {
    "Content-Type": "application/json",
    apikey: key
  };
  // Only legacy JWT service_role keys (eyJ...) should be sent as Bearer tokens;
  // new sb_secret_ keys are authenticated via the apikey header alone.
  if (!key.startsWith("sb_secret_")) {
    headers.Authorization = `Bearer ${key}`;
  }

  const res = await fetch(`${baseUrl}/rest/v1/rpc/${rpcName}`, {
    method: "POST",
    headers,
    body: JSON.stringify(payload)
  });

  if (!res.ok) {
    const errText = await res.text();
    throw new Error(`Supabase RPC ${rpcName} failed (${res.status}): ${errText}`);
  }

  return res.json();
}

export async function checkDistributedRateLimit(env, key, maxRequests, windowMs) {
  if (!checkRateLimit(key, maxRequests, windowMs)) {
    return false;
  }

  try {
    const allowed = await callSupabaseRpc(env, "check_rate_limit", {
      p_key: key,
      p_max_requests: maxRequests,
      p_window_seconds: Math.max(1, Math.ceil(windowMs / 1000))
    });
    return Boolean(allowed);
  } catch (err) {
    console.error("Distributed rate limit check failed, falling back to isolate limit:", err);
    return true;
  }
}
