import { mkdirSync, renameSync, rmSync, writeFileSync } from "node:fs";
import { homedir } from "node:os";
import { join } from "node:path";
import type { ExtensionAPI } from "@earendil-works/pi-coding-agent";

const headline = (text: string) => Array.from(text.replace(/\s+/gu, " ").trim()).slice(0, 80).join("");

export default function (pi: ExtensionAPI) {
  const mode = process.argv.indexOf("--mode");
  if (mode < 0 || process.argv[mode + 1] !== "rpc") return;

  const dir = join(homedir(), ".cache", "tern-agent-panel");
  const file = join(dir, `${process.pid}.json`);
  const temp = `${file}.tmp`;
  const parent = process.ppid;
  let autoTitle = "";
  let task = "";
  let published: { id: string; title: string } | undefined;

  function publish(id: string, name: string | undefined) {
    const title = name && name !== autoTitle ? headline(name) : task || headline(name ?? "");
    if (!title || (published?.id === id && published.title === title)) return;
    mkdirSync(dir, { recursive: true, mode: 0o700 });
    writeFileSync(temp, JSON.stringify({ parent, id, title }), { mode: 0o600 });
    renameSync(temp, file);
    published = { id, title };
  }

  pi.on("session_start", (_, ctx) => {
    autoTitle = task = "";
    publish(ctx.sessionManager.getSessionId(), ctx.sessionManager.getSessionName());
  });
  pi.on("session_info_changed", (event, ctx) => {
    if (event.name) publish(ctx.sessionManager.getSessionId(), event.name);
    else {
      rmSync(file, { force: true });
      published = undefined;
    }
  });
  pi.on("before_agent_start", (event, ctx) => {
    if (event.messageType !== "user") return;
    const section = event.prompt.match(/(?:^|\n)[ \t]*(?:任务|task)[：:][ \t]*(?:\r?\n[ \t]*)?([\s\S]+)/iu);
    if (section && !autoTitle) {
      autoTitle = headline(event.prompt);
      const lines = section[1].trim().split(/\r?\n/u);
      task = headline(lines[0]);
      if (/[：:]\s*$/u.test(lines[0])) {
        const files: string[] = [];
        for (const line of lines.slice(1)) {
          const item = line.match(/^\s*\d+[.)]\s+`?([^`\s]+[/\\][^`\s]+\.(?:md|mdx))`?\s*$/iu);
          if (!item) break;
          files.push(item[1]);
        }
        if (files.length) {
          const name = files[0].split(/[/\\]/u).pop()!.replace(/\.mdx?$/iu, "").replace(/[-_]+/gu, " ");
          task = headline(files.length > 1 ? `${name} +${files.length - 1}` : name);
        }
      }
    }
    publish(ctx.sessionManager.getSessionId(), ctx.sessionManager.getSessionName());
  });
  pi.on("session_shutdown", () => {
    rmSync(file, { force: true });
    published = undefined;
  });
}
