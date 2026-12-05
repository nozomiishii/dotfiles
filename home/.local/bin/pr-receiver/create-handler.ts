import { runAgent } from "./run-agent.ts";
import type { DispatchPayload } from "./types.ts";
import { validatePayload } from "./validate-payload.ts";
import { verifyBearerToken } from "./verify-bearer-token.ts";

/**
 * GET /health と POST /dispatch を処理する HTTP ハンドラを生成する。
 * Bearer 認証、ペイロード検証、同一 PR の二重起動防止（409）、同時実行上限（429）を担う。
 */
export function createHandler(options: {
  token: string;
  codeRoot: string;
  maxConcurrency?: number;
  runner?: (payload: DispatchPayload) => Promise<number>;
}) {
  const active = new Set<string>();
  const max = options.maxConcurrency ?? 3;
  const runner = options.runner ?? ((p) => runAgent(p, { codeRoot: options.codeRoot }));

  return async (req: Request): Promise<Response> => {
    const { pathname } = new URL(req.url);
    if (req.method === "GET" && pathname === "/health") return Response.json({ ok: true });
    if (req.method !== "POST" || pathname !== "/dispatch") {
      return Response.json({ error: "Not Found" }, { status: 404 });
    }
    if (!verifyBearerToken(req.headers.get("authorization"), options.token)) {
      return Response.json({ error: "Unauthorized" }, { status: 401 });
    }

    const body = await req.json().catch(() => null);
    const parsed = validatePayload(body);
    if (!parsed.ok) return Response.json({ error: parsed.error }, { status: 400 });

    const key = `${parsed.data.repo}#${parsed.data.prNumber}`;
    if (active.has(key)) return Response.json({ status: "already_running" }, { status: 409 });
    if (active.size >= max) return Response.json({ status: "too_many_requests" }, { status: 429 });

    active.add(key);
    void runner(parsed.data)
      .then((code) => {
        if (code !== 0) console.error(`[pr-receiver] 異常終了 (exit=${code}, pr=${key})`);
      })
      .catch((err) => console.error(`[pr-receiver] 実行エラー (${key}):`, err))
      .finally(() => active.delete(key));

    return Response.json(
      { status: "accepted", agent: parsed.data.agent, pr: key },
      { status: 202 },
    );
  };
}
