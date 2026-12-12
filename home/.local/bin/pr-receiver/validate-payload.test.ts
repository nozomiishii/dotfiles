import { describe, expect, test } from "bun:test";
import { validatePayload } from "./validate-payload.ts";

describe("validatePayload", () => {
  const valid = {
    agent: "antigravity",
    repo: "nozomiishii/dotfiles",
    prNumber: 2177,
    event: "issue_comment",
    url: "https://github.com/nozomiishii/dotfiles/pull/2177",
  };

  test("正常なペイロードを受け入れ、長すぎる commentBody を切り詰める", () => {
    const res = validatePayload({ ...valid, commentBody: "a".repeat(2000) });
    expect(res.ok).toBe(true);
    if (res.ok) expect(res.data.commentBody?.length).toBe(1500);
  });

  test("不正なエージェント・URL・改行入りイベントを拒否する", () => {
    expect(validatePayload({ ...valid, agent: "unknown" }).ok).toBe(false);
    expect(validatePayload({ ...valid, url: "https://github.com/other/repo/pull/1" }).ok).toBe(
      false,
    );
    expect(validatePayload({ ...valid, event: "comment\ninject" }).ok).toBe(false);
  });
});
