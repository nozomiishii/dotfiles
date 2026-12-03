import { existsSync, mkdirSync, readFileSync, writeFileSync } from "node:fs";
import { homedir } from "node:os";
import path from "node:path";
import { fileURLToPath } from "node:url";

const SOURCE = fileURLToPath(new URL("../home/.claude/settings.json", import.meta.url));
const TARGET = path.join(homedir(), ".gemini", "config", "config.json");

function convertRule(
  entry: string,
  actions: ("command" | "unsandboxed")[] = ["command"],
): string[] {
  const bash = /^Bash\((.+)\)$/.exec(entry);

  if (bash?.[1] !== undefined) {
    const raw = bash[1];

    return actions.map((a) => toCommandRule(raw, a)).filter((r): r is string => r !== null);
  }

  const webFetch = /^WebFetch\(domain:(.+)\)$/.exec(entry);

  if (webFetch?.[1] !== undefined) {
    const domain = webFetch[1].trim().replace(/^\*\./, "");

    return domain ? [`read_url(${domain})`] : [];
  }

  const edit = /^Edit\((~\/[^*?]+?)(?:\/\*\*)?\/?\)$/.exec(entry);

  if (edit?.[1] !== undefined) {
    return [`write_file(${homedir().replace(/\/+$/, "")}${edit[1].slice(1)})`];
  }

  return [];
}

function isRecord(value: unknown): value is Record<string, unknown> {
  return typeof value === "object" && value !== null && !Array.isArray(value);
}

function parseJsonRecord(text: string): Record<string, unknown> {
  const parsed: unknown = JSON.parse(text);

  return isRecord(parsed) ? parsed : {};
}

function toCommandRule(raw: string, action: "command" | "unsandboxed"): null | string {
  const body = raw
    .trim()
    .replace(/(?::\*| \*)$/, "")
    .trim();

  if (!body) {
    return null;
  }

  if (!body.includes("*")) {
    return `${action}(${body})`;
  }

  const pattern = body
    .split(/\s+/)
    .map((tok) => {
      if (!tok.includes("*")) {
        return tok.replaceAll(/[.+?^${}()|[\]\\]/g, String.raw`\$&`);
      }

      const r = tok.replaceAll(/[.+?^${}()|[\]\\]/g, String.raw`\$&`).replaceAll("*", ".*");

      return tok.startsWith("repos/") ? `/?${r}` : r;
    })
    .join(" ");

  return `${action}(regex:${pattern})`;
}

function toStringArray(value: unknown): string[] {
  if (!Array.isArray(value)) {
    return [];
  }

  return value.filter((item): item is string => typeof item === "string");
}

const claude = parseJsonRecord(readFileSync(SOURCE, "utf-8"));
const permissions = isRecord(claude.permissions) ? claude.permissions : {};
const claudeDeny = new Set(
  toStringArray(permissions.deny).flatMap((e) => convertRule(e, ["command", "unsandboxed"])),
);
const claudeAllow = new Set(
  toStringArray(permissions.allow)
    .flatMap((e) => convertRule(e))
    .filter((r) => !claudeDeny.has(r)),
);

if (process.argv.includes("--dry-run")) {
  process.stdout.write(
    `${JSON.stringify({ allow: [...claudeAllow], deny: [...claudeDeny] }, null, 2)}\n`,
  );
} else {
  const config = existsSync(TARGET) ? parseJsonRecord(readFileSync(TARGET, "utf-8")) : {};
  const userSettings = isRecord(config.userSettings) ? config.userSettings : {};
  const existing = isRecord(userSettings.globalPermissionGrants)
    ? userSettings.globalPermissionGrants
    : {};
  const deny = new Set([...toStringArray(existing.deny), ...claudeDeny]);
  const allow = new Set(
    [...toStringArray(existing.allow), ...claudeAllow].filter((r) => !deny.has(r)),
  );

  const next = {
    ...config,
    userSettings: {
      ...userSettings,
      globalPermissionGrants: {
        ...existing,
        allow: [...allow],
        deny: [...deny],
      },
    },
  };

  mkdirSync(path.dirname(TARGET), { mode: 0o700, recursive: true });
  writeFileSync(TARGET, `${JSON.stringify(next, null, 2)}\n`, { mode: 0o600 });
  process.stdout.write(
    `Synced ${String(allow.size)} allow / ${String(deny.size)} deny rules to ${TARGET}\n`,
  );
}
