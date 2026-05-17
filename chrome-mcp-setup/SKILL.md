---
name: chrome-mcp-setup
description: |
  Chrome DevTools MCP 环境配置。用于让 Claude Code 操控真实 Chrome 浏览器（登录态完整、无需 cookie）。
  Trigger when: 需要操控浏览器、配置 Chrome MCP、Chrome 调试端口无法连接、新项目需要浏览器自动化、BOSS直聘/小红书/知乎等需要登录的平台操作。
  Keywords: Chrome MCP, chrome-devtools, remote-debugging-port, .mcp.json, CDP, 浏览器自动化
---

# Chrome MCP Setup

让 Claude Code 通过 Chrome DevTools Protocol (CDP) 操控真实 Chrome 浏览器，保留所有登录态。

## 两层配置

Chrome MCP 需要两层配合：
1. **Chrome 端**：用调试模式启动，开启 `--remote-debugging-port=9222`
2. **Claude Code 端**：项目里配置 `.mcp.json`

## Step 1: 启动 Chrome 调试模式

### 方案 A：一键启动（推荐，已有配置）

桌面或启动目录有 `Chrome调试.bat`：
```bat
@echo off
chcp 65001 >nul
title Chrome 调试模式
set CHROME_DEBUG_PROFILE=%LOCALAPPDATA%\chrome-debug-profile
curl -s http://127.0.0.1:9222/json/version >nul 2>&1
if %errorlevel% equ 0 (
    echo Chrome 调试模式已在运行。
    timeout /t 3 >nul
    exit
)
taskkill /IM chrome.exe >nul 2>&1
timeout /t 2 >nul
start "" "C:\Program Files\Google\Chrome\Application\chrome.exe" --remote-debugging-port=9222 --user-data-dir="%CHROME_DEBUG_PROFILE%"
```

直接双击运行即可。它使用 `chrome-debug-profile` 独立用户目录，不影响日常 Chrome，且登录态会持久保留。

### 方案 B：手动启动

如果找不到 bat 文件：
```powershell
# 1. 完全关闭 Chrome
taskkill /IM chrome.exe /F 2>$null; Start-Sleep 2

# 2. 用调试模式启动（独立 profile，不影响日常使用）
& "C:\Program Files\Google\Chrome\Application\chrome.exe" --remote-debugging-port=9222 --user-data-dir="$env:LOCALAPPDATA\chrome-debug-profile"
```

### 验证 Chrome 调试端口

```powershell
curl http://127.0.0.1:9222/json/version 2>$null
```

返回 JSON（含 `Browser` 字段）即成功。如果 `Connection refused`，说明 Chrome 没按调试模式启动。

## Step 2: 配置项目的 .mcp.json

在项目根目录创建 `.mcp.json`：

```json
{
  "mcpServers": {
    "chrome-devtools": {
      "command": "npx",
      "args": ["-y", "@anthropic/mcp-server-chrome-devtools"]
    }
  }
}
```

创建后需重启 Claude Code 窗口。

## Step 3: 验证 MCP 可用

重启后，检查 MCP 工具是否加载：应该能看到 `mcp__chrome-devtools__navigate_page`、`mcp__chrome-devtools__take_snapshot`、`mcp__chrome-devtools__click` 等工具。

在 Chrome 里打开目标网站并登录（如 BOSS 直聘），登录态会在 `chrome-debug-profile` 中持久保留，下次重启 Chrome 调试模式后仍然登录。

## 常见问题

| 问题 | 原因 | 解法 |
|------|------|------|
| Connection refused :9222 | Chrome 没在调试模式 | 运行 Chrome调试.bat |
| MCP 工具不可见 | `.mcp.json` 新创建后未重启 | 重启 Claude Code |
| 登录态丢失 | 用了默认 Chrome profile（被任务管理器杀进程导致） | 用 `chrome-debug-profile` 独立目录 |
| Chrome 已经在运行 | 日常 Chrome 占用 | Chrome调试.bat 会自动关掉所有 Chrome 再重开 |
| Chrome 136+ 阻止调试端口 | Google 安全限制 | `--user-data-dir` 必须指向独立目录，不能是默认的 `%LOCALAPPDATA%\Google\Chrome\User Data` |
