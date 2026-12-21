# Tern Agent Panel

[English](README.md) · **简体中文**

在 [Tern](https://docs.stencil.so/tern/) 左侧栏底部查看当前窗口各个会话中的编程 Agent。面板按会话和标签页的顺序排列，运行状态变化时，列表位置保持不变。能识别父子关系时，子 Agent 会显示在主 Agent 下方。

<img src="assets/agent-panel.png" width="296" alt="Tern 的 Agents 面板示例，按 API Server 和 Web App 分组，展示主 Agent、Scout 和 Reviewer 子任务以及状态指示灯">

图中使用示例数据。Scout 和「补充组件测试」已完成，右侧绿点常亮。

## 安装

已在 macOS、Tern 1.0.1 和 Node.js 26 上验证。请确保 Tern 能从 `PATH` 找到 `tern` 和 `node`。插件内置图标，使用 Node.js 标准库和 macOS 自带的 `ps`、`lsof`，无需安装其他 Tern 插件或 npm 包。

```sh
tern plugin install github.com/charlielin/tern-agent-panel
tern plugin list
```

看到 `agent-panel` 就绪后，展开 Tern 左侧栏，在任意标签页启动 Agent。首次识别可能需要几秒钟。

## 使用

| 操作 | 效果 |
| --- | --- |
| 点击会话标题所在的 Agent 行 | 切换到对应的标签页和终端窗格 |
| 点击子 Agent | 跳转到所属主 Agent 的窗格 |
| 点击名称左侧的三角形 | 展开或折叠子树 |
| 悬停在 Agent 行上 | 查看完整标题和状态 |
| 按 `Ctrl + Option + J` | 跳到下一个需要处理的 Agent |
| 拖动 Agents 上方的分隔线 | 调整面板高度，松开后自动保存 |
| 点击 Agents 标题 | 折叠或展开整个面板 |

绿色圆点每 1.5 秒明暗变化一次，表示正在运行。橙色表示等待输入，红色表示失败。空心圆表示空闲，虚线圆表示状态未知。

**绿点常亮表示任务已完成。** 后台 Agent 完成一轮对话时，如果 Tern 发来完成通知，绿点就会常亮。打开该窗格、开始下一轮或需要输入时，提醒会清除。正在查看的 Agent 通常直接变为空闲。只报告空闲的客户端不会触发提醒。子 Agent 的常亮绿点表示任务记录显示它已完成。

## 客户端支持

| 客户端 | 识别范围 |
| --- | --- |
| OMP、Pi | 根据进程打开的会话日志和父会话记录构建多级子树 |
| Antigravity CLI | 可显示独立运行的子进程，进程内部的子任务可能不可见 |
| Claude Code、Codex | 根据可访问的会话日志和任务关联记录识别子 Agent |
| OpenCode、Gemini CLI、GitHub Copilot CLI | 识别前台进程并显示对应图标，尚未解析内部子任务 |
| 其他客户端 | Tern 标记为 Agent 的窗格使用通用机器人图标 |

OMP、Pi 和 Antigravity CLI 已在本机运行验证。其他客户端使用进程或日志样例验证。远程主机上的进程和日志可能无法从本机访问。即使主 Agent 可见，缺少日志或明确的父子关系时，子树也可能不完整。

## 数据访问

插件在本机读取 Tern 窗格信息、前台进程和相关会话日志，用于判断状态与父子关系。Pi 和 Antigravity CLI 缺少状态信息时，插件还会读取终端末尾几行。插件不会将会话内容上传到外部服务。屏幕共享时请注意侧栏中可见的会话标题。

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
tern plugin link "$PWD"
tern plugin reload agent-panel
```

修改源码后再次运行 `tern plugin reload agent-panel`。如需取消本地链接，运行 `tern plugin unlink agent-panel`。

## 图标来源

- [Oh My Pi](https://github.com/can1357/oh-my-pi/tree/main/site/public)、[Pi](https://github.com/homarr-labs/dashboard-icons/blob/main/svg/pi-coding-agent.svg) 和 [Antigravity](https://antigravity.google/assets/image/antigravity-logo.png)
- Codex、Claude、OpenCode、Gemini 和 GitHub Copilot 图标来自 [Lobe Icons](https://github.com/lobehub/lobe-icons)，许可见 [icons/LICENSE-lobehub](icons/LICENSE-lobehub)。
