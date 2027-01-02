// @see https://eslint.org/
// @see https://github.com/nozomiishii/config
import { base, defineConfig, n, prettier } from "@nozomiishii/config/eslint";

const browserUserscriptFiles = ["userscripts/**/*.ts"];
const userscriptViteConfigs = ["userscripts/*/vite.config.ts"];

export default defineConfig([
  {
    // ビルド済みの Tampermonkey 配布ファイルはソース側で lint するため対象外にする
    ignores: ["home/.config/tampermonkey/**"],
    name: "dotfiles/ignores",
  },

  ...base({ typescript: { tsconfigRootDir: import.meta.dirname } }),

  ...n().map((config) => ({
    ...config,
    ignores: [...(config.ignores ?? []), ...browserUserscriptFiles],
  })),

  ...n().map((config) => ({
    ...config,
    files: userscriptViteConfigs,
  })),

  ...prettier(),
]);
