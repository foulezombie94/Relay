import type { SupabaseClient, User } from "@supabase/supabase-js";

/** Reads a claim from a JWT payload without verifying it (the caller already validated the token). */
export function tokenClaim(token: string | undefined, claim: string): unknown {
  const payload = token?.split(".")[1];
  if (!payload) return undefined;
  try {
    const json = JSON.parse(
      new TextDecoder().decode(
        Uint8Array.from(atob(payload.replace(/-/g, "+").replace(/_/g, "/")), (c) =>
          c.charCodeAt(0),
        ),
      ),
    );
    return json && typeof json === "object" ? (json as Record<string, unknown>)[claim] : undefined;
  } catch {
    return undefined;
  }
}

export function hasVerifiedFactor(user: Pick<User, "factors"> | null | undefined) {
  return (user?.factors ?? []).some((factor) => factor.status === "verified");
}

/**
 * True when the account has a verified second factor but the current session
 * was not upgraded to aal2. Call after `auth.getUser()` validated the session:
 * the access token decoded here is the one the Auth server just accepted.
 */
export async function secondFactorPending(client: SupabaseClient, user: User) {
  if (!hasVerifiedFactor(user)) return false;
  const {
    data: { session },
  } = await client.auth.getSession();
  if (session?.user?.id === user.id) return tokenClaim(session.access_token, "aal") !== "aal2";
  // Cookie-less native clients have no stored session; getUser(token) already validated the JWT.
  const state = await authorizationStateFromRequest();
  if (state.status !== "valid_format") return true;
  return tokenClaim(state.token, "aal") !== "aal2";
}

async function authorizationStateFromRequest() {
  try {
    const { headers } = await import("next/headers");
    const { authorizationState } = await import("./native-bearer");
    return authorizationState((await headers()).get("authorization"));
  } catch {
    return { status: "absent" as const };
  }
}
