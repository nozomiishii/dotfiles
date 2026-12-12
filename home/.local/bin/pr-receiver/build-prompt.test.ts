import { describe, expect, test } from "bun:test";
import { buildPrompt } from "./build-prompt.ts";

describe("buildPrompt", () => {
  test("PR 情報と外部コメントの untrusted_comment 境界を含むプロンプトを作る", () => {
    const prompt = buildPrompt({
      agent: "antigravity",
      repo: "nozomiishii/dotfiles",
      prNumber: 2177,
      event: "issue_comment",
      url: "https://github.com/nozomiishii/dotfiles/pull/2177",
      actor: "nozomiishii",
      commentBody: "ここを直してください",
    });
    expect(prompt).toContain("nozomiishii/dotfiles#2177");
    expect(prompt).toContain("<untrusted_comment>\nここを直してください\n</untrusted_comment>");
  });
});
