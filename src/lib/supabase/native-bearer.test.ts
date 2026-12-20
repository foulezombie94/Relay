import { describe, expect, it } from "vitest";
import { authorizationState, nativeUserBearer } from "./native-bearer";

const jwt = "aaa.bbb.ccc";

describe("authorizationState", () => {
  it("marks a missing Authorization header as absent so cookies stay allowed", () => {
    expect(authorizationState(null)).toEqual({ status: "absent" });
    expect(authorizationState(undefined)).toEqual({ status: "absent" });
  });
  it("marks a correctly formed user Bearer as valid_format", () => {
    expect(authorizationState(`Bearer ${jwt}`)).toEqual({ status: "valid_format", token: jwt });
    expect(authorizationState(`bearer ${jwt}`)).toEqual({ status: "valid_format", token: jwt });
  });
  it("marks a present but incorrect Authorization header as malformed", () => {
    for (const header of [
      "",
      "   ",
      "Bearer",
      "Bearer ",
      "Bearer not-a-jwt",
      "Bearer aaa.bbb",
      "Bearer aaa..ccc",
      "Bearer zk_abc",
      "Bearer relay_zap_abc",
      "Bearer zmc_a_abc",
      "Basic abc",
      `Bearer ${jwt} extra`,
    ])
      expect(authorizationState(header), header).toEqual({ status: "malformed" });
  });
});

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
