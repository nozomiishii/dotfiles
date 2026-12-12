import { describe, expect, test } from "bun:test";
import { verifyBearerToken } from "./verify-bearer-token.ts";

describe("verifyBearerToken", () => {
  test("正しい Bearer トークンのみ許可する", () => {
    expect(verifyBearerToken("Bearer secret", "secret")).toBe(true);
    expect(verifyBearerToken("Bearer wrong", "secret")).toBe(false);
    expect(verifyBearerToken("secret", "secret")).toBe(false);
    expect(verifyBearerToken(null, "secret")).toBe(false);
    expect(verifyBearerToken("Bearer ", "")).toBe(false);
  });
});
