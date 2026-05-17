---
name: vscode-bridge
description: |
  Bridge between CLI Claude Code and VSCode Claude Code on the same Windows machine.
  Use when the user needs to: read what VSCode Claude last said, send commands to VSCode Claude,
  check if VSCode Claude is busy/idle, or coordinate between the two Claude instances.
  Triggers: "what did vscode claude say", "send to vscode claude", "check vscode claude status",
  "tell vscode claude", "ask vscode claude", "forward to vscode".
---

# vscode-bridge

Bridge between CLI Claude Code (this session) and the VSCode Claude Code extension running on the same machine.

## Architecture

Two Claude instances operate independently:
- **CLI Claude** (this one) — terminal-based, via cc-connect/Feishu bridge
- **VSCode Claude** — inside VS Code extension, stores conversations as JSONL files

Conversation history is at: `~/.claude/projects/<project-slug>/<uuid>.jsonl`

Each line is a JSON event. Key field: `entrypoint` — `"claude-vscode"` vs `"cli"` tells you which Claude it came from.

## Tool Reference

All tools are in the skill's `tools/` and `scripts/` directories.

### Reading VSCode Claude (primary method)

```
powershell -File "$env:USERPROFILE\.claude\skills\vscode-bridge\scripts\Read-Jsonl.ps1" [-TailLines 200] [-IncludeThinking]
```

Parses the latest JSONL file for the current project, extracts VSCode assistant messages.
Output: JSON with `latestMessage.text`, `lastN` array, `isProcessing` flag.

- **Default behavior**: Returns last message text and last 5 messages, excludes thinking blocks
- **Add `-IncludeThinking`** to get thinking blocks too
- **Add `-TailLines 500`** if conversation is very long

### Sending to VSCode Claude

```
powershell -File "$env:USERPROFILE\.claude\skills\vscode-bridge\scripts\Send-Message.ps1" "your message" [-Send] [-Filter "project name"]
```

Finds the VSCode window, pastes text via Clipboard+Crtl+V (handles Chinese).  
Options:
- **`-Send`**: Press Enter after pasting (to actually submit the message)
- **`-Filter "name"`**: Match VSCode window title containing this text (default: "Test")

### Checking Status

```
powershell -File "$env:USERPROFILE\.claude\skills\vscode-bridge\scripts\Get-VsCodeStatus.ps1"
```

Three-pronged check: JSONL last write time → file lock → CPU delta.  
Output JSON: `busy` (true/false), `method`, `lastActivity`.

### Low-Level Tools (when scripts break)

| Tool | Purpose |
|------|---------|
| `tools/VscBridge.Window.exe` | Find VSCode window: `/filter:"Test"` → JSON with handle/pid/title |
| `tools/VscBridge.SendKeys.exe` | Paste text: `/handle:12345 /text:"msg" [/send]` |
| `tools/VscBridge.UIA.exe` | Fallback reader: `/handle:12345 [/limit:50]` |

## Workflows

### READ: Get VSCode Claude's latest response

Priority: JSONL parsing > UIA fallback.

```powershell
# Primary - JSONL parsing (recommended)
powershell -File "$env:USERPROFILE\.claude\skills\vscode-bridge\scripts\Read-Jsonl.ps1"
```

If JSONL parsing returns `"found": false`:
1. The VSCode Claude session for this project may not exist yet — alert the user
2. Fall back to UIA: find window → read text — `tools/VscBridge.UIA.exe /handle:<from Window.exe>`

### SEND: Forward a message to VSCode Claude

```powershell
# Paste without sending (let the user review first)
powershell -File "$env:USERPROFILE\.claude\skills\vscode-bridge\scripts\Send-Message.ps1" "message here"

# Paste AND send (fire-and-forget)
powershell -File "$env:USERPROFILE\.claude\skills\vscode-bridge\scripts\Send-Message.ps1" "message here" -Send
```

**Important**: If the user just wants to relay information, paste without `-Send` so they can review and press Enter manually.

### STATUS: Check if VSCode Claude is busy

```powershell
powershell -File "$env:USERPROFILE\.claude\skills\vscode-bridge\scripts\Get-VsCodeStatus.ps1"
```

Interpretation:
- `busy: true, method: "jsonl"` — assistant response in progress (last event is vscode assistant, timestamp < 60s ago)
- `busy: true, method: "file-lock"` — JSONL file is locked (being written)
- `busy: true, method: "cpu"` — VSCode process is CPU-heavy
- `busy: false` — idle, safe to send commands

### WAIT: Wait for VSCode Claude to finish

When the user wants to wait for VSCode Claude to complete before acting:

```powershell
# Poll status every 3 seconds up to 2 minutes
$maxWait = 120; $interval = 3; $elapsed = 0
while ($elapsed -lt $maxWait) {
    $status = powershell -File "$env:USERPROFILE\.claude\skills\vscode-bridge\scripts\Get-VsCodeStatus.ps1" | ConvertFrom-Json
    if (-not $status.busy) { Write-Output "Done"; break }
    Start-Sleep $interval; $elapsed += $interval
}
```

## Project Detection

The current project slug is derived from the working directory:
- `E:\Projects\Vault\Test` → `e--Projects-Vault-Test`
- `E:\Projects\money` → `e--Projects-money`

JSONL files are at: `~/.claude/projects/<slug>/`

The Read and Status scripts auto-detect from `Get-Location`. For non-current projects, pass `-ProjectPath "E:\Projects\money"`.

## Troubleshooting

| Issue | Cause | Fix |
|-------|-------|-----|
| Window not found | VSCode window title doesn't match `-Filter` | Try without filter, or match exact title substring |
| SendKeys "could not focus" | VSCode is elevated (admin) | Click VSCode window once manually to grant foreground permission |
| Chinese garbled | Clipboard API failure | Ensure `[STAThread]` is on the SendKeys exe (it is) |
| Read returns nothing | No VSCode sessions for this project | Open VSCode Claude and start a conversation first |
| JSONL file locked | VSCode Claude is writing | Wait a few seconds and retry |
| UIA returns empty | Claude panel not in focus | Click the Claude chat panel in VSCode |

## Edge Cases

- **Multiple VSCode windows**: Window.exe prefers windows matching `-Filter` in title. The first matching window wins.
- **VSCode minimized**: SendKeys.exe restores the window before pasting.
- **Very long conversations**: `-TailLines` limits JSONL reading. Default 200 lines covers ~5-10 turns.
- **Tool compilation needed**: Run `scripts/Build-Tools.ps1` if .exe files are missing or outdated.
