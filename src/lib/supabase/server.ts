import "server-only";
import { createClient } from "@supabase/supabase-js";
import { createServerClient } from "@supabase/ssr";
import { cookies, headers } from "next/headers";
import { sessionCookieOptions } from "./session";
import { getSupabaseConfig } from "./config";
import { supabaseFetch } from "./fetch";
import {
  authorizationState,
  MalformedAuthorizationError,
  type AuthorizationState,
} from "./native-bearer";
import type { SupabaseClient } from "@supabase/supabase-js";

export { MalformedAuthorizationError };

export async function readAuthorizationState(): Promise<AuthorizationState> {
  try {
    return authorizationState((await headers()).get("authorization"));
  } catch {
    /* Build-time evaluation has no request headers. */
    return { status: "absent" };
  }
}

/** Cookie sessions use getUser(); a valid Bearer format requires getUser(token). */
export async function verifiedUser(client: SupabaseClient) {
  const state = await readAuthorizationState();
  if (state.status === "malformed") throw new MalformedAuthorizationError();
  if (state.status === "valid_format") return client.auth.getUser(state.token);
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
  const state = await readAuthorizationState();
  if (state.status === "malformed") throw new MalformedAuthorizationError();
  if (state.status === "valid_format") {
    return createClient(config.url, config.key, {
      global: {
        fetch: userJwtFetch(state.token, config.key),
        headers: { Authorization: `Bearer ${state.token}` },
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
