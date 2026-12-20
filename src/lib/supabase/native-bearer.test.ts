import { describe, expect, it } from "vitest";
import { nativeUserBearer, presentedBearer } from "./native-bearer";

const jwt = "aaa.bbb.ccc";

describe("presentedBearer", () => {
  it("treats a missing Authorization header as cookie mode", () => {
    expect(presentedBearer(null)).toBeUndefined();
    expect(presentedBearer(undefined)).toBeUndefined();
  });
  it("keeps any presented Authorization exclusive, including invalid Bearers", () => {
    expect(presentedBearer(`Bearer ${jwt}`)).toBe(jwt);
    expect(presentedBearer("Bearer not-a-jwt")).toBe("not-a-jwt");
    expect(presentedBearer("Bearer zk_abc")).toBe("zk_abc");
    expect(presentedBearer("Bearer")).toBe("");
    expect(presentedBearer("Basic abc")).toBe("");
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
