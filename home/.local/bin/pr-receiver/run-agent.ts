import { $ } from "bun";
import { existsSync, statSync } from "node:fs";
import { homedir } from "node:os";
import { join } from "node:path";
import { buildPrompt } from "./build-prompt.ts";
import { resolveRepoWorkdir } from "./resolve-repo-workdir.ts";
import type { DispatchPayload } from "./types.ts";

/**
 * 対象リポジトリのディレクトリで担当エージェント CLI を Bun.$ で起動し、終了コードを返す。
 * PR_RECEIVER_* と Claude 実行時の ANTHROPIC_API_KEY は子プロセスの環境変数から除外する。
 */
export async function runAgent(
  payload: DispatchPayload,
  options: { codeRoot: string; home?: string; t3Provider?: string; t3Model?: string },
): Promise<number> {
  const workdir = resolveRepoWorkdir(options.codeRoot, payload.repo);
  if (!workdir || !existsSync(workdir) || !statSync(workdir).isDirectory()) {
    console.error(`[pr-receiver] 作業ディレクトリが存在しません: ${workdir ?? payload.repo}`);
    return 1;
  }

  const prompt = buildPrompt(payload);
  const env: Record<string, string> = {};
  for (const [k, v] of Object.entries(process.env)) {
    if (v !== undefined && !k.startsWith("PR_RECEIVER_")) env[k] = v;
  }

  switch (payload.agent) {
    case "antigravity":
      return (await $`agy -p -- ${prompt}`.cwd(workdir).env(env).nothrow()).exitCode;
    case "claude": {
      delete env.ANTHROPIC_API_KEY;
      return (await $`claude -p -- ${prompt}`.cwd(workdir).env(env).nothrow()).exitCode;
    }
    case "codex":
      return (
        await $`codex exec --skip-git-repo-check -C ${workdir} -- ${prompt}`
          .cwd(workdir)
          .env(env)
          .nothrow()
      ).exitCode;
    case "t3-code": {
      const t3 = join(options.home ?? homedir(), ".t3", "bin", "t3");
      const title = `${payload.repo}#${payload.prNumber}`;
      const repoName = payload.repo.split("/")[1]!;
      const extra: string[] = [];
      if (options.t3Provider) extra.push("--provider", options.t3Provider);
      if (options.t3Model) extra.push("--model", options.t3Model);
      return (
        await $`${t3} thread start --title ${title} ${extra} -- ${repoName} ${prompt}`
          .cwd(workdir)
          .env(env)
          .nothrow()
      ).exitCode;
    }
  }
}
