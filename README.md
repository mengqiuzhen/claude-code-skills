# Claude Code Skills

个人 Claude Code 定制 Skill 集合。

## Skills

### clash-proxy

网络操作代理 Skill。当执行 pip install / npm install / curl / git clone 等外网操作时，自动检查 Clash 代理状态、设置 PowerShell 环境变量并提供正确的回退方案。

### chrome-mcp-setup

Chrome DevTools MCP 环境配置 Skill。让 Claude Code 操控真实 Chrome 浏览器，保留完整登录态，无需 cookie。

### vscode-bridge

CLI Claude Code 与 VSCode Claude Code 扩展之间的桥接工具。支持读取 VSCode Claude 的最新消息、发送消息到 VSCode Claude、检查 VSCode Claude 状态。

## 安装

将对应目录复制到 `~/.claude/skills/`：

```bash
cp -r clash-proxy ~/.claude/skills/
cp -r chrome-mcp-setup ~/.claude/skills/
cp -r vscode-bridge ~/.claude/skills/
```

重启 Claude Code 后即可使用。
