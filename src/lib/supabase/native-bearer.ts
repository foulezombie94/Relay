const reservedToken = /^(zk_|relay_zap_|zmc_)/;

/** User JWTs only. Public API, Zapier and MCP keys keep their own authenticators. */
export function nativeUserBearer(authorization: string | null | undefined) {
  const match = authorization?.match(/^Bearer\s+(\S+)$/i);
  const token = match?.[1];
  if (!token || reservedToken.test(token)) return undefined;
  if (token.split(".").length !== 3) return undefined;
  return token;
}
