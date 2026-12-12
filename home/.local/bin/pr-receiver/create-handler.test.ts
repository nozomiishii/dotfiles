import { describe, expect, test } from "bun:test";
import { createHandler } from "./create-handler.ts";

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
