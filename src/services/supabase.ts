import { createClient } from "@supabase/supabase-js";

const url = import.meta.env.VITE_SUPABASE_URL?.trim() ?? "";
const key = import.meta.env.VITE_SUPABASE_PUBLISHABLE_KEY?.trim() ?? "";

function validProjectUrl(value: string): boolean {
  try {
    const parsed = new URL(value);
    return parsed.protocol === "https:" && parsed.hostname.endsWith(".supabase.co") &&
      (parsed.pathname === "/" || parsed.pathname === "") && !parsed.username &&
      !parsed.password && !parsed.search && !parsed.hash;
  } catch {
    return false;
  }
}

export const supabaseConfigured = validProjectUrl(url) && key.startsWith("sb_publishable_") && key.length > 20;

// Only the public publishable key may be used in a browser. RLS comes in Module 3/5.
export const supabase = supabaseConfigured ? createClient(url, key) : null;
