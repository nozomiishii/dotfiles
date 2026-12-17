import { resolve, sep } from "node:path";

const OWNER_RE = /^[a-zA-Z0-9](?:[a-zA-Z0-9-]*[a-zA-Z0-9])?$/;
const REPO_RE = /^[a-zA-Z0-9_][a-zA-Z0-9._-]*$/;

/**
 * owner/repo 形式を検証し、codeRoot 配下の安全な作業ディレクトリ絶対パスを返す。
 * パストラバーサルや先頭ハイフンなど不正な名前の場合は null を返す。
 */
export function resolveRepoWorkdir(codeRoot: string, repo: string): string | null {
  const [owner, name, extra] = repo.split("/");
  if (!owner || !name || extra !== undefined || name === "." || name === "..") return null;
  if (!OWNER_RE.test(owner) || !REPO_RE.test(name)) return null;
  const root = resolve(codeRoot);
  const target = resolve(root, repo);
  return target.startsWith(root + sep) ? target : null;
}
