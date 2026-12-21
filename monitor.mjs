import { execFile } from 'node:child_process';
import { promisify } from 'node:util';
import { basename } from 'node:path';
import { createInterface } from 'node:readline';
import { inspectAgent as omp } from './omp.mjs';
import { inspectAgent as agy } from './agy.mjs';
import { inspectAgent as other } from './other.mjs';

const run = promisify(execFile);
const cache = new Map();
const options = { timeout: 2500, maxBuffer: 8 * 1024 * 1024 };
const adapters = new Map([['agy', agy], ['omp', omp], ['pi', omp], ['codex', other], ['claude', other]]);
const kinds = new Map([...adapters.keys(), 'opencode', 'gemini', 'copilot'].map(k => [k, k]));
for (const [alias, kind] of Object.entries({
  antigravity: 'agy', 'claude-code': 'claude', 'codex-cli': 'codex', 'opencode-ai': 'opencode',
  'gemini-cli': 'gemini', 'github-copilot': 'copilot', 'copilot-cli': 'copilot',
})) kinds.set(alias, kind);

function identify(proc) {
  const [command, script] = proc.argv;
  const executable = basename(command || proc.name).toLowerCase();
  const kind = kinds.get(executable.replace(/\.[cm]?js$/, '')) || kinds.get(proc.name.toLowerCase());
  if (kind) return kind;
  if (!script || !['node', 'bun', 'bunx', 'npx'].includes(executable)) return;
  const parts = script.toLowerCase().split('/');
  const pkg = parts.lastIndexOf('node_modules');
  if (pkg >= 0) {
    const name = parts[pkg + 1]?.startsWith('@') ? parts[pkg + 2] : parts[pkg + 1];
    if (kinds.has(name)) return kinds.get(name);
  }
  return kinds.get(parts.at(-1).replace(/\.[cm]?js$/, ''));
}

async function foreground({ pane, hint, cwd }, window) {
  const old = cache.get(pane);
  if (old && old.hint === hint && Date.now() < old.until) return old.agent;
  const { stdout } = await run('tern', ['process', String(pane), '--window', window, '--json'], options);
  const proc = JSON.parse(stdout).foreground;
  const kind = proc && identify(proc);
  const agent = kind && { pane, pid: proc.pid, kind, cwd };
  cache.set(pane, { hint, agent, until: Date.now() + 15000 });
  return agent;
}

async function sample({ panes, window }) {
  const live = new Set(panes.map(p => p.pane));
  for (const pane of cache.keys()) if (!live.has(pane)) cache.delete(pane);
  const agents = [];
  for (const p of panes) {
    try {
      const agent = await foreground(p, window);
      if (agent) agents.push(agent);
    } catch (e) { console.error(`pane ${p.pane}: ${e.code || e.name}`); }
  }
  const descendants = new Map();
  if (agents.some(a => a.kind === 'agy')) {
    const { stdout } = await run('/bin/ps', ['-axo', 'pid=,ppid=,comm='], options);
    for (const line of stdout.split('\n')) {
      const match = line.match(/^\s*(\d+)\s+(\d+)\s+(.+)$/);
      if (!match) continue;
      const parent = Number(match[2]);
      if (!descendants.has(parent)) descendants.set(parent, []);
      descendants.get(parent).push({ pid: Number(match[1]), name: basename(match[3]) });
    }
  }
  const files = new Map(agents.filter(a => adapters.has(a.kind) && a.kind !== 'agy').map(a => [a.pid, []]));
  if (files.size) {
    const { stdout } = await run('/usr/sbin/lsof', ['-nP', '-Fpn', '-p', [...files.keys()].join(',')], options)
      .catch(e => { if (e.code === 1) return e; throw e; });
    let current;
    for (const line of stdout.split('\n')) {
      if (line.startsWith('p')) current = files.get(Number(line.slice(1)));
      if (line.startsWith('n/') && line.endsWith('.jsonl')) current?.push(line.slice(1));
    }
  }
  return Promise.all(agents.map(async agent => {
    const { kind, pane, pid } = agent;
    const inspect = adapters.get(kind);
    if (!inspect) return { pane, kind };
    try {
      return { pane, kind, ...await inspect({ ...agent, descendants, files: files.get(pid) }) };
    } catch (e) {
      console.error(`${kind} ${pane}: ${e.code || e.name}`);
      return { pane, kind, state: 'unknown' };
    }
  }));
}

for await (const line of createInterface({ input: process.stdin })) {
  try { console.log(JSON.stringify(await sample(JSON.parse(line)))); }
  catch (e) { console.error(e.code || e.name); console.log('[]'); }
}
