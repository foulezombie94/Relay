const reservedToken = /^(zk_|relay_zap_|zmc_)/;
const bearerFormat = /^Bearer\s+(\S+)$/i;

export type AuthorizationState =
  { status: "absent" } | { status: "valid_format"; token: string } | { status: "malformed" };

export class MalformedAuthorizationError extends Error {
  readonly status = 401;
  constructor() {
    super("Connexion requise.");
    this.name = "MalformedAuthorizationError";
  }
}

/**
 * Three exclusive Authorization states:
 * - absent: no header, cookie sessions allowed
 * - valid_format: Bearer user JWT, JWT validation required
 * - malformed: header present but unusable, HTTP 401, never cookies
 */
export function authorizationState(authorization: string | null | undefined): AuthorizationState {
  if (authorization == null) return { status: "absent" };
  const token = authorization.trim().match(bearerFormat)?.[1];
  if (!token || reservedToken.test(token) || !isUserJwt(token)) return { status: "malformed" };
  return { status: "valid_format", token };
}

function isUserJwt(token: string) {
  const parts = token.split(".");
  return parts.length === 3 && parts.every((part) => part.length > 0);
}

/** User JWTs only. Public API, Zapier and MCP keys keep their own authenticators. */
export function nativeUserBearer(authorization: string | null | undefined) {
  const state = authorizationState(authorization);
  return state.status === "valid_format" ? state.token : undefined;
}
