import "server-only";
import { createClient } from "@supabase/supabase-js";
import { createServerClient } from "@supabase/ssr";
import { cookies, headers } from "next/headers";
import { sessionCookieOptions } from "./session";
import { getSupabaseConfig } from "./config";
import { supabaseFetch } from "./fetch";
import { presentedBearer } from "./native-bearer";
import type { SupabaseClient } from "@supabase/supabase-js";

export async function readPresentedBearer() {
  try {
    return presentedBearer((await headers()).get("authorization"));
  } catch {
    /* Build-time evaluation has no request headers. */
    return undefined;
  }
}

/** Cookie sessions use getUser(); a presented Bearer is validated with getUser(token) only. */
export async function verifiedUser(client: SupabaseClient) {
  const bearer = await readPresentedBearer();
  if (bearer !== undefined) return client.auth.getUser(bearer || "invalid");
  return client.auth.getUser();
}

/** Force the caller JWT onto every PostgREST/Storage request so RLS runs as that user. */
function userJwtFetch(token: string, publishableKey: string): typeof fetch {
  return (input, init) => {
    const headers = new Headers(init?.headers);
    headers.set("Authorization", `Bearer ${token}`);
    headers.set("apikey", publishableKey);
    return supabaseFetch(input, { ...init, headers });
  };
}

export async function db() {
  const config = getSupabaseConfig();
  const bearer = await readPresentedBearer();
  // A presented Authorization header never falls back to cookies or another identity.
  if (bearer !== undefined) {
    const token = bearer || "invalid";
    return createClient(config.url, config.key, {
      global: {
        fetch: userJwtFetch(token, config.key),
        headers: { Authorization: `Bearer ${token}` },
      },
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
