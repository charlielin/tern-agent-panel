import { open, stat } from 'node:fs/promises';
import path from 'node:path';

// Open session logs are append-only in normal operation. Keep only the metadata
// needed for the tree, and consume new bytes on subsequent polls.
const cache = new Map();

async function readSession(file) {
  try {
    const info = await stat(file);
    let entry = cache.get(file);
    if (!entry || entry.ino !== info.ino || entry.offset > info.size) {
      entry = { ino: info.ino, offset: 0, remainder: Buffer.alloc(0), session: null, state: 'unknown' };
      cache.set(file, entry);
    }
    if (entry.offset === info.size) return entry;
    const handle = await open(file, 'r');
    try {
      const bytes = Buffer.allocUnsafe(info.size - entry.offset);
      const { bytesRead } = await handle.read(bytes, 0, bytes.length, entry.offset);
      entry.offset += bytesRead;
      const data = entry.remainder.length ? Buffer.concat([entry.remainder, bytes.subarray(0, bytesRead)]) : bytes.subarray(0, bytesRead);
      let start = 0;
      for (let end; (end = data.indexOf(10, start)) !== -1; start = end + 1) {
        let record;
        try { record = JSON.parse(data.toString('utf8', start, end)); } catch { continue; }
        if (record.type === 'session') entry.session = { id: record.id, parent: record.parentSession };
        else if (record.type === 'message') {
          const message = record.message;
          if (message?.role === 'user' || message?.role === 'toolResult') entry.state = 'working';
          else if (message?.role === 'assistant') {
            if (message.stopReason === 'error' || message.stopReason === 'aborted') entry.state = 'failed';
            else if (message.stopReason === 'stop') entry.state = 'done';
            else entry.state = 'working';
          }
        } else if (record.type === 'custom' && record.customType === 'tool_execution_start') entry.state = 'working';
      }
      entry.remainder = Buffer.from(data.subarray(start));
    } finally {
      await handle.close();
    }
    return entry;
  } catch (error) {
    if (error.code === 'ENOENT' || error.code === 'EACCES' || error.code === 'EISDIR') {
      cache.delete(file);
      return undefined;
    }
    throw error;
  }
}

export async function inspectAgent({ files, kind }) {
  if (kind !== 'omp' && kind !== 'pi') return undefined;
  const paths = [...new Set(files.filter(file => file.endsWith('.jsonl')))];
  const sessions = new Map();
  for (const file of paths) {
    const entry = await readSession(file);
    if (typeof entry?.session?.id === 'string') sessions.set(file, entry);
  }
  const roots = [...sessions].filter(([, entry]) => !entry.session.parent);
  if (roots.length !== 1) return undefined;
  const [rootFile, root] = roots[0];
  const children = new Map();
  for (const [file, entry] of sessions) {
    const parent = entry.session.parent;
    if (!parent || !sessions.has(parent)) continue;
    const siblings = children.get(parent) ?? [];
    siblings.push(file);
    children.set(parent, siblings);
  }
  function branch(file, ancestors) {
    if (ancestors.has(file)) return [];
    const next = new Set(ancestors).add(file);
    return (children.get(file) ?? []).map(child => {
      const entry = sessions.get(child);
      return { id: entry.session.id, name: path.basename(child, '.jsonl'), state: entry.state, children: branch(child, next) };
    });
  }
  return { state: root.state === 'done' ? 'idle' : root.state, children: branch(rootFile, new Set()) };
}
