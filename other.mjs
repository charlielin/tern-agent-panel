import { open, readdir, readFile, stat } from 'node:fs/promises';
import { basename, dirname, join } from 'node:path';
import { StringDecoder } from 'node:string_decoder';

// Cache only structural metadata and states, never transcript content.
const logs = new Map();
const directories = new Map();
const metadata = new Map();

async function entries(path) {
  try {
    const info = await stat(path);
    const cached = directories.get(path);
    if (cached && cached.mtime === info.mtimeMs) return cached.names;
    const names = await readdir(path);
    directories.set(path, { mtime: info.mtimeMs, names });
    return names;
  } catch {
    directories.delete(path);
    return [];
  }
}

function record(log, row, kind) {
  if (kind === 'codex') {
    const p = row.payload || {};
    if (row.type === 'session_meta') {
      const spawn = p.source?.subagent?.thread_spawn || {};
      log.id = p.id;
      log.parent = p.parent_thread_id || spawn.parent_thread_id;
      log.name = spawn.agent_nickname || p.agent_nickname || spawn.agent_role || p.agent_role;
    } else if (row.type === 'event_msg') {
      if (p.type === 'task_started' || p.type === 'turn_started') log.state = 'working';
      else if (p.type === 'task_complete' || p.type === 'turn_complete') log.state = 'done';
      else if (p.type === 'turn_aborted') log.state = 'idle';
      else if (p.type === 'error') log.state = 'failed';
      else if (p.type === 'approval_requested') log.state = 'waiting_input';
      else if (p.type === 'sub_agent_activity' && p.agent_thread_id) {
        const previous = log.children.get(p.agent_thread_id) || {};
        const state = p.kind === 'started' ? 'working' : p.kind === 'completed' ? 'done' : p.kind === 'failed' ? 'failed' : previous.state;
        log.children.set(p.agent_thread_id, { ...previous, state });
      }
    }
    return;
  }
  if (row.type === 'assistant') {
    log.state = row.message?.stop_reason === 'end_turn' ? 'done' : 'working';
    for (const item of row.message?.content || []) {
      if (item.type === 'tool_use' && (item.name === 'Agent' || item.name === 'Task') && item.id) {
        log.calls.add(item.id);
      }
    }
  } else if (row.type === 'user') {
    log.state = 'working';
    const result = row.toolUseResult;
    for (const item of Array.isArray(row.message?.content) ? row.message.content : []) {
      if (item.type !== 'tool_result' || !log.calls.has(item.tool_use_id)) continue;
      if (result?.status !== 'async_launched') log.finished.set(item.tool_use_id, item.is_error ? 'failed' : 'done');
      if (result?.agentId) log.children.set(result.agentId, { call: item.tool_use_id });
    }
  }
}

async function transcript(path, kind) {
  try {
    const info = await stat(path);
    let log = logs.get(path);
    if (!log || log.ino !== info.ino || info.size < log.offset) {
      log = { ino: info.ino, offset: 0, partial: '', decoder: new StringDecoder('utf8'), state: 'unknown', children: new Map(), calls: new Set(), finished: new Map() };
      logs.set(path, log);
    }
    if (info.size === log.offset) return log;
    const handle = await open(path, 'r');
    try {
      const buffer = Buffer.alloc(info.size - log.offset);
      const { bytesRead } = await handle.read(buffer, 0, buffer.length, log.offset);
      log.offset += bytesRead;
      const lines = (log.partial + log.decoder.write(buffer.subarray(0, bytesRead))).split('\n');
      log.partial = lines.pop();
      for (const line of lines) {
        try { record(log, JSON.parse(line), kind); } catch { /* incomplete or malformed record */ }
      }
    } finally {
      await handle.close();
    }
    return log;
  } catch {
    return undefined;
  }
}

async function claude(path) {
  const root = await transcript(path, 'claude');
  if (!root) return undefined;
  const dir = join(dirname(path), basename(path, '.jsonl'), 'subagents');
  const names = await entries(dir);
  const agents = new Map();
  for (const name of names) {
    const match = /^agent-(.+)\.jsonl$/.exec(name);
    if (!match) continue;
    const log = await transcript(join(dir, name), 'claude');
    if (!log) continue;
    let meta = {};
    try { meta = JSON.parse(await readFile(join(dir, `agent-${match[1]}.meta.json`), 'utf8')); } catch { /* metadata is optional */ }
    agents.set(match[1], { log, call: meta.toolUseId, name: meta.agentType });
  }
  function children(parent, seen) {
    const out = [];
    for (const [id, agent] of agents) {
      if (seen.has(id)) continue;
      const call = agent.call || parent.children.get(id)?.call;
      if (!call || !parent.calls.has(call)) continue;
      const next = new Set(seen); next.add(id);
      out.push({ id, name: agent.name || `Agent ${id}`, state: parent.finished.get(call) || agent.log.state, children: children(agent.log, next) });
    }
    return out;
  }
  return { state: root.state === 'done' ? 'idle' : root.state, children: children(root, new Set()) };
}

async function codexMeta(path) {
  if (metadata.has(path)) return metadata.get(path);
  try {
    const handle = await open(path, 'r');
    try {
      const buffer = Buffer.alloc(16384);
      const { bytesRead } = await handle.read(buffer, 0, buffer.length, 0);
      const end = buffer.indexOf(10);
      if (end < 0 || end >= bytesRead) return undefined;
      const row = JSON.parse(buffer.subarray(0, end).toString('utf8'));
      if (row.type !== 'session_meta' || !row.payload?.id) return undefined;
      const p = row.payload;
      const spawn = p.source?.subagent?.thread_spawn || {};
      const result = { id: p.id, parent: p.parent_thread_id || spawn.parent_thread_id };
      metadata.set(path, result);
      return result;
    } finally { await handle.close(); }
  } catch { return undefined; }
}

async function codex(path) {
  const root = await transcript(path, 'codex');
  if (!root?.id) return undefined;
  // Index the session's date and today's date, including adjacent days.
  const day = dirname(path);
  const sessions = dirname(dirname(dirname(day)));
  const date = new Date(`${basename(dirname(dirname(day)))}-${basename(dirname(day))}-${basename(day)}T12:00:00Z`);
  const paths = new Map();
  const descendants = new Map();
  if (!Number.isNaN(date.valueOf())) {
    const dates = new Set();
    for (const base of [date, new Date()]) for (const delta of [-1, 0, 1]) {
      dates.add(new Date(base.valueOf() + delta * 86400000).toISOString().slice(0, 10));
    }
    for (const value of dates) {
      const d = new Date(`${value}T12:00:00Z`);
      const dir = join(sessions, String(d.getUTCFullYear()), String(d.getUTCMonth() + 1).padStart(2, '0'), String(d.getUTCDate()).padStart(2, '0'));
      for (const name of await entries(dir)) {
        const match = /^rollout-.*-([0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12})\.jsonl$/i.exec(name);
        if (!match) continue;
        const file = join(dir, name);
        paths.set(match[1], file);
        const meta = await codexMeta(file);
        if (meta?.parent && meta.id === match[1]) {
          if (!descendants.has(meta.parent)) descendants.set(meta.parent, new Set());
          descendants.get(meta.parent).add(meta.id);
        }
      }
    }
  }
  async function children(parent, seen) {
    const out = [];
    const ids = new Set([...parent.children.keys(), ...(descendants.get(parent.id) || [])]);
    for (const id of ids) {
      const activity = parent.children.get(id) || {};
      if (seen.has(id)) continue;
      const child = paths.has(id) ? await transcript(paths.get(id), 'codex') : undefined;
      if (child && (child.id !== id || (child.parent && child.parent !== parent.id))) continue;
      const next = new Set(seen); next.add(id);
      const state = activity.state === 'failed' || activity.state === 'done' ? activity.state : child?.state === 'unknown' || !child ? activity.state || 'unknown' : child.state;
      out.push({ id, name: child?.name || `Agent ${id}`, state, children: child ? await children(child, next) : [] });
    }
    return out;
  }
  return { state: root.state === 'done' ? 'idle' : root.state, children: await children(root, new Set([root.id])) };
}

export async function inspectAgent({ files, kind }) {
  if (kind !== 'claude' && kind !== 'codex') return undefined;
  const path = files.find(file => kind === 'claude'
    ? /\/projects\/[^/]+\/[^/]+\.jsonl$/.test(file)
    : /\/sessions\/\d{4}\/\d{2}\/\d{2}\/rollout-.*\.jsonl$/.test(file));
  if (!path) return undefined;
  return kind === 'claude' ? claude(path) : codex(path);
}
