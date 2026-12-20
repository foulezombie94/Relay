import { describe, expect, it } from "vitest";
import { nativeUserBearer } from "./native-bearer";

const jwt = "aaa.bbb.ccc";

describe("nativeUserBearer", () => {
  it("reads a user JWT and ignores reserved machine tokens", () => {
    expect(nativeUserBearer(`Bearer ${jwt}`)).toBe(jwt);
    expect(nativeUserBearer("Bearer zk_abc")).toBeUndefined();
    expect(nativeUserBearer("Bearer relay_zap_abc")).toBeUndefined();
    expect(nativeUserBearer("Bearer zmc_a_abc")).toBeUndefined();
    expect(nativeUserBearer("Bearer not-a-jwt")).toBeUndefined();
    expect(nativeUserBearer(null)).toBeUndefined();
  });
});
