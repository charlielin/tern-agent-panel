# Tern Agent Panel

**English** · [简体中文](README.zh-CN.md)

Track coding agents across every session in the current [Tern](https://docs.stencil.so/tern/) window. The panel sits at the bottom of the sidebar and follows your session and tab order. Agents stay in place as their status changes. Expand an agent to see its subtasks when the client reports parent and child relationships.

<img src="assets/agent-panel-en.png" width="296" alt="Two Tern sessions with Scout and Reviewer working under Refactor login in the API Server session">

The screenshot uses sample sessions. The two blue dots show a completed subtask and a background agent that finished a turn.

## Installation

Tested on macOS with Tern 1.0.1 and Node.js 26. Make sure `tern` and `node` are on Tern’s `PATH`. The plugin bundles its icons and uses Node.js built-ins and the macOS tools `ps` and `lsof`. It requires no additional Tern plugins or npm packages.

```sh
tern plugin install github.com/charlielin/tern-agent-panel
tern plugin list
```

Once `agent-panel` is ready, open the sidebar and start an agent in any tab. Initial detection can take a few seconds.

## Using the panel

| Action | Result |
| --- | --- |
| Click an agent | Switch to its tab and focus its pane |
| Click a subagent | Focus the parent agent’s pane |
| Click the triangle beside a name | Expand or collapse that branch |
| Hover over a row | See the full title and status |
| Press `Ctrl + Option + J` | Jump to the next agent that needs attention |
| Drag the divider above Agents | Resize the panel and save its height on release |
| Click the Agents heading | Collapse or expand the panel |

A green dot pulses every 1.5 seconds while an agent works. Orange means the agent needs input. Red indicates failure. A hollow circle means idle, and a dotted circle means the status is unknown.

**When does a blue dot appear?** An agent in the focused pane usually returns directly to idle when its turn ends. For a background pane, a blue dot appears when Tern reports completion. Focusing the pane, starting another turn, or entering the waiting-for-input state clears the dot. Clients that only report idle won’t trigger this notification. A blue dot beside a subagent means its task log records completion.

## Client support

| Client | What the panel can detect |
| --- | --- |
| OMP and Pi | Nested subagents linked by parent session records in open session logs |
| Antigravity CLI | Child processes, though tasks running inside the same process may be invisible |
| Claude Code and Codex | Subagents linked through accessible session logs and task records |
| OpenCode, Gemini CLI and GitHub Copilot CLI | Foreground processes and client icons. Internal tasks are not tracked. |
| Other clients | A generic robot icon for panes Tern identifies as agents |

OMP, Pi and Antigravity CLI were tested with live sessions. Other clients were tested using sample process or log data. Remote processes and logs may be inaccessible from your machine. Missing logs or parent references can leave gaps in the tree.

## Local data access

The plugin reads Tern pane metadata, foreground process details and relevant session logs locally. When status information is missing for Pi or Antigravity CLI, it also reads the last few lines of terminal output. It does not upload session content. Keep in mind that session titles are visible when sharing your screen.

## Updating and uninstalling

To update a GitHub installation, run the following command.

```sh
tern plugin install github.com/charlielin/tern-agent-panel --force
```

To uninstall, run `tern plugin remove agent-panel`.

## Local development

```sh
git clone https://github.com/charlielin/tern-agent-panel.git
cd tern-agent-panel
tern plugin link "$PWD"
tern plugin reload agent-panel
```

Run `tern plugin reload agent-panel` after editing the source. Use `tern plugin unlink agent-panel` to remove the local link.

## Icon credits

- [Oh My Pi](https://github.com/can1357/oh-my-pi/tree/main/site/public), [Pi](https://github.com/homarr-labs/dashboard-icons/blob/main/svg/pi-coding-agent.svg) and [Antigravity](https://antigravity.google/assets/image/antigravity-logo.png)
- Codex, Claude, OpenCode, Gemini and GitHub Copilot icons come from [Lobe Icons](https://github.com/lobehub/lobe-icons). See the [bundled license](icons/LICENSE-lobehub).
