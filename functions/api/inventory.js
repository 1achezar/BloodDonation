import { callSupabaseRpc, jsonResponse } from "../_lib/supabase.js";

export async function onRequestGet({ env }) {
  try {
    const data = await callSupabaseRpc(env, "get_public_inventory");
    return jsonResponse(data, 200);
  } catch (err) {
    console.error("inventory error:", err);
    return jsonResponse({ error: "Backend not configured" }, 503);
  }
}
