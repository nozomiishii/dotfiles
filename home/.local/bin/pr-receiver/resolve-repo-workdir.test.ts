import { describe, expect, test } from "bun:test";
import { resolveRepoWorkdir } from "./resolve-repo-workdir.ts";

describe("resolveRepoWorkdir", () => {
  test("パストラバーサルや先頭ハイフンを拒否し、正常な repo のパスを解決する", () => {
    for (const bad of ["../..", "../.ssh", "foo/..", "./foo", "-evil/repo", "owner/-repo"]) {
      expect(resolveRepoWorkdir("/tmp/Code", bad)).toBeNull();
    }
    expect(resolveRepoWorkdir("/tmp/Code", "nozomiishii/dotfiles")).toBe(
      "/tmp/Code/nozomiishii/dotfiles",
    );
  });
});
