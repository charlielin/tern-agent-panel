// All Antigravity panes share one process snapshot per refresh.
// Process ancestry is observable without inspecting conversations or their contents.
export function inspectAgent({ pid, descendants }) {
  function childrenOf(parent) {
    const children = [];
    for (const child of descendants.get(parent) ?? []) {
      const nested = childrenOf(child.pid);
      if (child.name === 'antigravity' || child.name === 'agy') {
        children.push({ id: `agy:${child.pid}`, name: 'Antigravity', state: 'unknown', children: nested });
      } else {
        children.push(...nested);
      }
    }
    return children;
  }

  return { children: childrenOf(Number(pid)) };
}
