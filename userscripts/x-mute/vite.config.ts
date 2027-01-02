import path from "node:path";
import { defineConfig } from "vite";
import monkey from "vite-plugin-monkey";

const rawUrl =
  "https://raw.githubusercontent.com/nozomiishii/dotfiles/main/home/.config/tampermonkey/x-mute.user.js";

export default defineConfig({
  build: {
    emptyOutDir: false,
    minify: false,
    outDir: path.resolve(import.meta.dirname, "../../home/.config/tampermonkey"),
  },
  plugins: [
    monkey({
      entry: path.resolve(import.meta.dirname, "index.ts"),
      scriptFile: "x-mute.user.js",
      userscript: {
        author: "Nozomi Ishii",
        description:
          "Add a quick mute button to X timeline posts that also sends Not interested feedback",
        downloadURL: rawUrl,
        grant: "none",
        icon: "https://www.google.com/s2/favicons?sz=64&domain=x.com",
        match: ["https://x.com/*", "https://twitter.com/*"],
        name: "X Quick Mute",
        namespace: "nozomiishii",
        updateURL: rawUrl,
        version: "0.1.0",
      },
    }),
  ],
});
