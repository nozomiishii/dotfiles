import { readdir } from "node:fs/promises";
import path from "node:path";
import { build } from "vite";

const userscriptsDir = path.resolve(import.meta.dirname, "../userscripts");
const entries = await readdir(userscriptsDir, { withFileTypes: true });
const scriptDirs = entries
  .filter((entry) => entry.isDirectory())
  .map((entry) => entry.name)
  .toSorted((left, right) => left.localeCompare(right));

for (const name of scriptDirs) {
  const configFile = path.resolve(userscriptsDir, name, "vite.config.ts");

  await build({ configFile });
}
