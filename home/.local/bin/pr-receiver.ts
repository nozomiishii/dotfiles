#!/usr/bin/env bun
// GitHub Webhook ルーターから PR イベントを受信し、ローカル CLI（agy / t3 / claude / codex）で自動回復を起動する。
// 各ツールの公式アプリに PR 自動修復が備わったら撤去する前提の一時運用。

import { homedir } from "node:os";
import { join } from "node:path";
import { createHandler } from "./pr-receiver/create-handler.ts";
import { runAgent } from "./pr-receiver/run-agent.ts";

const token = process.env.PR_RECEIVER_TOKEN ?? "";
if (!token) process.exit(0);

const port = Number(process.env.PR_RECEIVER_PORT) || 8789;
const codeRoot = process.env.PR_RECEIVER_CODE_ROOT || join(homedir(), "Code");

const server = Bun.serve({
  hostname: "127.0.0.1",
  port,
  fetch: createHandler({
    token,
    codeRoot,
    runner: (p) =>
      runAgent(p, {
        codeRoot,
        t3Provider: process.env.PR_RECEIVER_T3_PROVIDER,
        t3Model: process.env.PR_RECEIVER_T3_MODEL,
      }),
  }),
});

for (const sig of ["SIGINT", "SIGTERM"] as const) {
  process.on(sig, () => {
    server.stop();
    process.exit(0);
  });
}

console.log(`[pr-receiver] listening on http://127.0.0.1:${port}`);
