const reservedToken = /^(zk_|relay_zap_|zmc_)/;

/**
 * Authorization header presented by the caller.
 * `undefined` means no Authorization header, so cookie sessions may be used.
 * Any presented value, including an invalid Bearer, is exclusive: cookies must not be read.
 */
export function presentedBearer(authorization: string | null | undefined) {
  if (authorization == null) return undefined;
  const trimmed = authorization.trim();
  if (!trimmed) return undefined;
  const match = trimmed.match(/^Bearer(?:\s+(\S+))?$/i);
  if (match) return match[1] ?? "";
  return "";
}

/** User JWTs only. Public API, Zapier and MCP keys keep their own authenticators. */
export function nativeUserBearer(authorization: string | null | undefined) {
  const token = presentedBearer(authorization);
  if (!token || reservedToken.test(token)) return undefined;
  if (token.split(".").length !== 3) return undefined;
  return token;
}
