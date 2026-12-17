import { resolveRepoWorkdir } from "./resolve-repo-workdir.ts";
import { ALLOWED_AGENTS, type AgentName, type DispatchPayload } from "./types.ts";

const SINGLE_LINE_RE = /^[^\r\n]{1,100}$/;

/**
 * Webhook ルーターから受け取った JSON ボディを検証し、安全な DispatchPayload へ変換する。
 */
export function validatePayload(
  input: unknown,
): { ok: true; data: DispatchPayload } | { ok: false; error: string } {
  if (!input || typeof input !== "object" || Array.isArray(input)) {
    return { ok: false, error: "JSON object is required" };
  }
  const o = input as Record<string, unknown>;
  if (typeof o.agent !== "string" || !(ALLOWED_AGENTS as readonly string[]).includes(o.agent)) {
    return { ok: false, error: "Unsupported agent" };
  }
  if (typeof o.repo !== "string" || !resolveRepoWorkdir("/tmp", o.repo)) {
    return { ok: false, error: "Invalid repo" };
  }
  if (typeof o.prNumber !== "number" || !Number.isInteger(o.prNumber) || o.prNumber <= 0) {
    return { ok: false, error: "Invalid prNumber" };
  }
  if (typeof o.event !== "string" || !SINGLE_LINE_RE.test(o.event.trim())) {
    return { ok: false, error: "Invalid event" };
  }
  if (o.url !== `https://github.com/${o.repo}/pull/${o.prNumber}`) {
    return { ok: false, error: "Invalid PR URL" };
  }
  if (o.actor !== undefined && (typeof o.actor !== "string" || !SINGLE_LINE_RE.test(o.actor))) {
    return { ok: false, error: "Invalid actor" };
  }
  return {
    ok: true,
    data: {
      agent: o.agent as AgentName,
      repo: o.repo,
      prNumber: o.prNumber,
      event: o.event.trim(),
      url: o.url,
      commentBody: typeof o.commentBody === "string" ? o.commentBody.slice(0, 1500) : undefined,
      actor: typeof o.actor === "string" ? o.actor : undefined,
    },
  };
}
