export const ALLOWED_AGENTS = ["antigravity", "t3-code", "claude", "codex"] as const;
export type AgentName = (typeof ALLOWED_AGENTS)[number];

export type DispatchPayload = {
  agent: AgentName;
  repo: string;
  prNumber: number;
  event: string;
  url: string;
  commentBody?: string;
  actor?: string;
};
