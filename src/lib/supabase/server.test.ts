import { afterEach, beforeEach, describe, expect, it, vi } from "vitest";

const request = vi.hoisted(() => ({
  authorization: null as string | null,
  cookiesRead: 0,
}));

vi.mock("server-only", () => ({}));
vi.mock("next/headers", () => ({
  headers: async () => ({
    get: (name: string) => (name.toLowerCase() === "authorization" ? request.authorization : null),
  }),
  cookies: async () => {
    request.cookiesRead += 1;
    return { getAll: () => [], set: () => undefined };
  },
}));

import { db, verifiedUser } from "./server";

const jwt = "aaa.bbb.ccc";
const publishable = "sb_publishable_fixture";

beforeEach(() => {
  request.authorization = null;
  request.cookiesRead = 0;
  process.env.NEXT_PUBLIC_RELAY_ENVIRONMENT = "test";
  process.env.NEXT_PUBLIC_SUPABASE_PROJECT_REF = "fixture";
  process.env.NEXT_PUBLIC_RELAY_PRODUCTION_PROJECT_REF = "prod";
  process.env.NEXT_PUBLIC_SUPABASE_URL = "https://fixture.supabase.co";
  process.env.NEXT_PUBLIC_SUPABASE_PUBLISHABLE_KEY = publishable;
});

afterEach(() => vi.unstubAllGlobals());

async function restAuthorization(authorization: string | null) {
  request.authorization = authorization;
  const seen: string[] = [];
  vi.stubGlobal("fetch", async (_input: RequestInfo | URL, init?: RequestInit) => {
    seen.push(new Headers(init?.headers).get("Authorization") ?? "");
    return new Response("[]", { status: 200, headers: { "content-type": "application/json" } });
  });
  const client = await db();
  await client.from("memberships").select("role");
  return { client, seen };
}

describe("native Bearer database identity", () => {
  it("sends the user JWT to PostgREST so RLS runs as that user", async () => {
    const { seen } = await restAuthorization(`Bearer ${jwt}`);
    expect(request.cookiesRead).toBe(0);
    expect(seen.length).toBeGreaterThan(0);
    expect(seen.every((value) => value === `Bearer ${jwt}`)).toBe(true);
    expect(seen.some((value) => value.includes(publishable))).toBe(false);
  });

  it("never falls back to cookies when the Bearer is invalid", async () => {
    const { client, seen } = await restAuthorization("Bearer not-a-jwt");
    expect(request.cookiesRead).toBe(0);
    expect(seen.every((value) => value === "Bearer not-a-jwt")).toBe(true);
    const getUser = vi.spyOn(client.auth, "getUser");
    await verifiedUser(client);
    expect(getUser).toHaveBeenCalledWith("not-a-jwt");
  });

  it("never falls back to cookies when Authorization is present but unusable", async () => {
    const { seen } = await restAuthorization("Basic abc");
    expect(request.cookiesRead).toBe(0);
    expect(seen.every((value) => value === "Bearer invalid")).toBe(true);
  });

  it("keeps cookie sessions when no Authorization header is sent", async () => {
    request.authorization = null;
    await db();
    expect(request.cookiesRead).toBe(1);
  });
});
