# JSONL Conversation Format

Each conversation is stored as a `.jsonl` file at: `~/.claude/projects/<project-slug>/<uuid>.jsonl`

## Line Format

One JSON object per line. Core fields:

| Field | Type | Description |
|-------|------|-------------|
| `type` | string | Event type: `"user"`, `"assistant"`, `"queue-operation"`, `"file-history-snapshot"` |
| `entrypoint` | string | Source: `"claude-vscode"` or `"cli"` |
| `timestamp` | string | ISO 8601 timestamp |
| `sessionId` | string | UUID grouping events into one conversation |
| `uuid` | string | Unique event ID |
| `parentUuid` | string\|null | Parent event UUID (builds conversation tree) |
| `message` | object | Message payload (see below) |
| `cwd` | string | Working directory at time of event |

## Message Payload

### User Messages (`type: "user"`)
```json
{
  "message": {
    "role": "user",
    "content": "text of the message"
  }
}
```

### Assistant Messages (`type: "assistant"`)
```json
{
  "message": {
    "role": "assistant",
    "model": "deepseek-v4-pro",
    "content": [
      {"type": "thinking", "thinking": "..."},
      {"type": "text", "text": "..."},
      {"type": "tool_use", "id": "...", "name": "Read", "input": {...}},
      {"type": "tool_result", "tool_use_id": "...", "content": "..."}
    ],
    "stop_reason": "end_turn",
    "usage": {
      "input_tokens": 380,
      "output_tokens": 150
    }
  }
}
```

### Content Block Types

| Type | Contains | Key Field |
|------|----------|-----------|
| `"thinking"` | Model's internal reasoning | `thinking` |
| `"text"` | Visible response text | `text` |
| `"tool_use"` | Tool call request | `name`, `input` |
| `"tool_result"` | Tool call result | `content` |

## Distinguishing CLI vs VSCode

The `entrypoint` field is the key discriminator:
- `"claude-vscode"` — VSCode Claude Code extension
- `"cli"` — CLI Claude Code (this session)

To find VSCode Claude's messages in a mixed session directory:
```powershell
$events | Where-Object { $_.entrypoint -eq "claude-vscode" -and $_.type -eq "assistant" }
```
