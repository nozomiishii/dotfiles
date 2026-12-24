// @see https://oxc.rs/docs/guide/usage/formatter/config
// @see https://github.com/nozomiishii/config

import nozomiishii from "@nozomiishii/config/oxfmt";
import { defineConfig } from "oxfmt";

export default defineConfig({
  ...nozomiishii,
  ignorePatterns: [
    ...nozomiishii.ignorePatterns,
    // エディタの UI から開くと oxc は jsonc として末尾カンマを付け、CLI は json として外すため
    "home/Library/Application Support/Code/User/settings.json",
    "home/Library/Application Support/Code/User/keybindings.json",
  ],
});
