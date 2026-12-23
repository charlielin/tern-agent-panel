# Tern Agent Panel

[English](README.md) · **简体中文**

在 [Tern](https://docs.stencil.so/tern/) 左侧栏底部查看当前窗口各个会话中的编程 Agent。每个识别到的 Agent 窗格占一行。面板按会话和标签页顺序排列，状态变化时位置保持不变。

<img src="assets/agent-panel.png" width="296" alt="六个 Agent 窗格按 API Server 和 Web App 两个会话分组">

示例中的「补充组件测试」已完成，右侧绿点常亮。

## 安装

插件完全使用 Tern 内置的 Luau 运行，图标随插件提供，无需额外安装工具或其他插件。已在 macOS 的 Tern 1.0.2 上验证。

```sh
tern plugin install github.com/charlielin/tern-agent-panel
tern plugin list
```

看到 `agent-panel` 就绪后，展开 Tern 左侧栏，在任意标签页启动 Agent。首次识别可能需要几秒钟。

## 使用

| 操作 | 效果 |
| --- | --- |
| 点击会话标题所在的 Agent 行 | 切换到对应的标签页和终端窗格 |
| 悬停在 Agent 行上 | 查看完整标题和状态 |
| 按 `Ctrl + Option + J` | 跳到下一个需要处理的 Agent |
| 拖动 Agents 上方的分隔线 | 调整面板高度，松开后自动保存 |
| 在命令面板运行 `Agent Panel：切换浮窗与侧栏` | 将列表移到窗口右上角，跨标签页保持可见。再次运行或点击「回到侧栏」即可还原 |
| 点击 Agents 标题 | 折叠或展开整个面板 |

绿色圆点每 1.5 秒明暗变化一次，表示正在运行。橙色表示等待输入，红色表示失败。空心圆表示空闲，虚线圆表示状态未知。

**绿点常亮表示后台 Agent 已结束一轮对话。** 收到 Tern 的完成通知，或观察到后台 Agent 从运行变为空闲时，面板会点亮绿点。打开该窗格、开始下一轮或需要输入时，提醒会清除。面板加载时已经空闲的 Agent 仍显示空心圆。

## 客户端支持

面板根据 Tern 提供的程序名或命令识别 OMP、Pi、Antigravity CLI、Claude Code、Codex、OpenCode、Gemini CLI 和 GitHub Copilot CLI。Tern 标记为 Agent 的其他窗格使用通用机器人图标。如果启动器隐藏了实际命令，且 Tern 未将窗格标记为 Agent，该窗格可能不会显示。对于从 Shell 启动的 OMP，面板也会根据 Tern 是否上报会话文件来识别，无需打开该文件。

Antigravity CLI 优先显示 Tern 窗口提供的标题。窗口只提供程序名时，面板向本地 Tern 宿主查询原始窗格标题。两处都没有标题时显示 `agy`。

安装随插件提供的 Pi 扩展后，面板会在本机父 Agent 下显示正在运行的 Pi ACP 会话。子行使用 Pi 会话名。自动生成的会话名只截取到提示词前言时，子行显示提示词中明确标出的任务。Pi 进程退出后，子行自动移除。

从本地链接插件时，在仓库根目录运行以下命令，再启动新的 Pi ACP 会话。

```sh
mkdir -p ~/.pi/agent/extensions
ln -s "$PWD/pi/agent-panel.ts" ~/.pi/agent/extensions/tern-agent-panel.ts
```

## 数据访问

插件通过 Tern 读取窗格标题、程序名、命令、Agent 状态和本机进程信息。Pi 或 Antigravity CLI 缺少状态信息时，插件还会读取终端末尾几行。插件不读取会话日志，也不上传会话内容。屏幕共享时请注意侧栏中可见的会话标题。

## 更新与移除

通过 GitHub 安装后，运行以下命令更新插件。

```sh
tern plugin install github.com/charlielin/tern-agent-panel --force
```

如需卸载，运行 `tern plugin remove agent-panel`。

## 本地开发

```sh
git clone https://github.com/charlielin/tern-agent-panel.git
cd tern-agent-panel
tern plugin test .
tern plugin link "$PWD"
tern plugin reload agent-panel
```

修改源码后再次运行 `tern plugin reload agent-panel`。如需取消本地链接，运行 `tern plugin unlink agent-panel`。

## 图标来源

- [Oh My Pi](https://github.com/can1357/oh-my-pi/tree/main/site/public)、[Pi](https://github.com/homarr-labs/dashboard-icons/blob/main/svg/pi-coding-agent.svg) 和 [Antigravity](https://antigravity.google/assets/image/antigravity-logo.png)
- Codex、Claude、OpenCode、Gemini 和 GitHub Copilot 图标来自 [Lobe Icons](https://github.com/lobehub/lobe-icons)，许可见 [icons/LICENSE-lobehub](icons/LICENSE-lobehub)。
