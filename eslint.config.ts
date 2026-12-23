// @see https://eslint.org/
// @see https://github.com/nozomiishii/config
import { defineConfig, node } from "@nozomiishii/config/eslint";

export default defineConfig([
  {
    // Tampermonkey のブラウザ用 IIFE スクリプトは Node / ESM 前提の lint 対象にしない
    ignores: ["home/.config/tampermonkey/**"],
    name: "dotfiles/ignores",
  },

  ...node({ typescript: { tsconfigRootDir: import.meta.dirname } }),
]);
