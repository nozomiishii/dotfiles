import { createHash, timingSafeEqual } from "node:crypto";

/**
 * Authorization ヘッダの Bearer トークンを SHA-256 ダイジェストの定数時間比較で検証する。
 */
export function verifyBearerToken(authHeader: string | null, expectedToken: string): boolean {
  if (!authHeader?.startsWith("Bearer ") || !expectedToken) return false;
  const actual = createHash("sha256").update(authHeader.slice(7)).digest();
  const expected = createHash("sha256").update(expectedToken).digest();
  return timingSafeEqual(actual, expected);
}
