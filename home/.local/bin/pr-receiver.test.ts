import { describe, expect, test } from "bun:test";
import {
  createHandler,
  resolveRepoWorkdir,
  validatePayload,
  verifyBearerToken,
} from "./pr-receiver.ts";

describe("verifyBearerToken", () => {
  test("正しいトークンのみ許可する", () => {
    expect(verifyBearerToken("Bearer secret", "secret")).toBe(true);
    expect(verifyBearerToken("Bearer wrong", "secret")).toBe(false);
    expect(verifyBearerToken("secret", "secret")).toBe(false);
    expect(verifyBearerToken(null, "secret")).toBe(false);
  });
});

describe("resolveRepoWorkdir", () => {
  test("パストラバーサルと先頭ハイフンを拒否する", () => {
    for (const bad of ["../..", "../.ssh", "foo/..", "./foo", "-evil/repo", "owner/-repo"]) {
      expect(resolveRepoWorkdir("/tmp/Code", bad)).toBeNull();
    }
    expect(resolveRepoWorkdir("/tmp/Code", "nozomiishii/dotfiles")).toBe(
      "/tmp/Code/nozomiishii/dotfiles",
    );
  });
});

describe("validatePayload", () => {
  const valid = {
    agent: "antigravity",
    repo: "nozomiishii/dotfiles",
    prNumber: 2177,
    event: "issue_comment",
    url: "https://github.com/nozomiishii/dotfiles/pull/2177",
  };

  test("正常なペイロードを受け入れ、不正なエージェント・URL・改行を拒否する", () => {
    expect(validatePayload(valid).ok).toBe(true);
    expect(validatePayload({ ...valid, agent: "unknown" }).ok).toBe(false);
    expect(validatePayload({ ...valid, url: "https://github.com/other/repo/pull/1" }).ok).toBe(
      false,
    );
    expect(validatePayload({ ...valid, event: "comment\ninject" }).ok).toBe(false);
  });
});

describe("createHandler", () => {
  test("認証・重複実行(409)・同時実行上限(429)とロック解放を正しく扱う", async () => {
    let release!: () => void;
    const gate = new Promise<void>((r) => {
      release = r;
    });
    const handler = createHandler({
      token: "secret",
      codeRoot: "/tmp",
      maxConcurrency: 1,
      runner: async () => {
        await gate;
        return 0;
      },
    });

    const post = (body: unknown, auth = "Bearer secret") =>
      handler(
        new Request("http://127.0.0.1/dispatch", {
          method: "POST",
          headers: { authorization: auth, "content-type": "application/json" },
          body: JSON.stringify(body),
        }),
      );

    const payload = {
      agent: "claude",
      repo: "nozomiishii/dotfiles",
      prNumber: 1,
      event: "issue_comment",
      url: "https://github.com/nozomiishii/dotfiles/pull/1",
    };

    expect((await handler(new Request("http://127.0.0.1/health"))).status).toBe(200);
    expect((await post(payload, "Bearer bad")).status).toBe(401);
    expect((await post(payload)).status).toBe(202);
    expect((await post(payload)).status).toBe(409);
    expect(
      (
        await post({
          ...payload,
          prNumber: 2,
          url: "https://github.com/nozomiishii/dotfiles/pull/2",
        })
      ).status,
    ).toBe(429);

    release();
    await Bun.sleep(10);
    expect((await post(payload)).status).toBe(202);
  });
});
