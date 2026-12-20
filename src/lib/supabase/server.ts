import "server-only";
import { createClient } from "@supabase/supabase-js";
import { createServerClient } from "@supabase/ssr";
import { cookies, headers } from "next/headers";
import { sessionCookieOptions } from "./session";
import { getSupabaseConfig } from "./config";
import { supabaseFetch } from "./fetch";
import { nativeUserBearer } from "./native-bearer";
export async function db() {
  const config = getSupabaseConfig();
  let authorization: string | null = null;
  try {
    authorization = (await headers()).get("authorization");
  } catch {
    /* Build-time evaluation has no request headers. */
  }
  const bearer = nativeUserBearer(authorization);
  // Native clients send the Supabase access token. RLS still uses that user JWT.
  if (bearer) {
    return createClient(config.url, config.key, {
      global: { fetch: supabaseFetch, headers: { Authorization: `Bearer ${bearer}` } },
      auth: { persistSession: false, autoRefreshToken: false, detectSessionInUrl: false },
    });
  }
  const jar = await cookies();
  return createServerClient(config.url, config.key, {
    cookieOptions: sessionCookieOptions(),
    global: { fetch: supabaseFetch },
    cookies: {
      getAll: () => jar.getAll(),
      setAll(items) {
        try {
          items.forEach(({ name, value, options }) => jar.set(name, value, options));
        } catch {
          /* Read-only server rendering; proxy persists refresh cookies. */
        }
      },
    },
  });
}
