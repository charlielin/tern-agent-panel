# Tern Agent Panel

**English** · [简体中文](README.zh-CN.md)

Track coding agents across every session in the current [Tern](https://docs.stencil.so/tern/) window. Each detected agent pane gets one row at the bottom of the sidebar. Rows follow your session and tab order and stay in place as status changes.

<img src="assets/agent-panel-en.png" width="296" alt="Six agent panes grouped under API Server and Web App">

In this example, Add UI tests has finished and its green dot stays lit.

## Installation

The plugin runs entirely inside Tern using its built-in Luau runtime. It bundles its icons and requires no additional tools or plugins. Tested on macOS with Tern 1.0.2.

```sh
tern plugin install github.com/charlielin/tern-agent-panel
tern plugin list
```

Once `agent-panel` is ready, open the sidebar and start an agent in any tab. Initial detection can take a few seconds.

## Using the panel

| Action | Result |
| --- | --- |
| Click an agent | Switch to its tab and focus its pane |
| Hover over a row | See the full title and status |
| Press `Ctrl + Option + J` | Jump to the next agent that needs attention |
| Drag the divider above Agents | Resize the panel and save its height on release |
| Run `Agent Panel：切换浮窗与侧栏` in the command palette | Float the list in the top right across tabs. Run again or click `回到侧栏` to dock it |
| Click the Agents heading | Collapse or expand the panel |

A green dot pulses every 1.5 seconds while an agent works. Orange means the agent needs input. Red indicates failure. A hollow circle means idle, and a dotted circle means the status is unknown.

**A steady green dot marks a background turn that ended.** The panel shows it when Tern reports completion or when it sees the agent go from working to idle in the background. Opening the pane, starting another turn or waiting for input clears the reminder. An agent already idle when the panel loads stays idle.

## Client support

The panel recognizes OMP, Pi, Antigravity CLI, Claude Code, Codex, OpenCode, Mistral Vibe, Gemini CLI and GitHub Copilot CLI by the program or command Tern reports. Other panes marked as agents by Tern get a generic robot icon. If a launcher hides the command and Tern does not identify the pane as an agent, the pane may be missing. The panel also recognizes OMP in a shell when Tern reports a session file, without opening the file.

Antigravity CLI rows use the title reported by Tern. When the window reports only the program name, the panel checks the local Tern host for the original pane title. If neither provides a title, the panel shows `agy`.

With the bundled Pi extension installed, the panel shows active Pi ACP sessions as named children of their local parent Agent. It uses the Pi session name or the task heading when the automatically generated name contains prompt boilerplate. Rows disappear when their Pi process exits.

For a locally linked plugin, link the extension into Pi’s global extension directory, then start a new Pi ACP session.

```sh
mkdir -p ~/.pi/agent/extensions
ln -s "$PWD/pi/agent-panel.ts" ~/.pi/agent/extensions/tern-agent-panel.ts
```

## Local data access

The plugin reads pane titles, program names, commands, agent status and local process metadata through Tern. When status information is missing for Pi or Antigravity CLI, it also reads the last few lines of terminal output. It does not open session logs or upload session content. Session titles are visible when sharing your screen.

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
tern plugin test .
tern plugin link "$PWD"
tern plugin reload agent-panel
```

Run `tern plugin reload agent-panel` after editing the source. Use `tern plugin unlink agent-panel` to remove the local link.

## Icon credits

- [Oh My Pi](https://github.com/can1357/oh-my-pi/tree/main/site/public), [Pi](https://github.com/homarr-labs/dashboard-icons/blob/main/svg/pi-coding-agent.svg) and [Antigravity](https://antigravity.google/assets/image/antigravity-logo.png)
- Codex, Claude, OpenCode, Gemini and GitHub Copilot icons come from [Lobe Icons](https://github.com/lobehub/lobe-icons). See the [bundled license](icons/LICENSE-lobehub).
