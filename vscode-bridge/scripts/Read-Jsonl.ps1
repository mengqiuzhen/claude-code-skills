param(
    [int]$TailLines = 300,
    [switch]$IncludeThinking,
    [string]$ProjectPath = $null,
    [int]$MaxTextLength = 800
)

$ErrorActionPreference = "SilentlyContinue"

# Determine project slug
if (-not $ProjectPath) { $ProjectPath = (Get-Location).Path }
$projectSlug = $ProjectPath -replace '^([A-Z]):\\', '$1--' -replace '\\', '-' -replace '/', '-'
$projectSlug = $projectSlug.Substring(0,1).ToLower() + $projectSlug.Substring(1)

$jsonlDir = "$env:USERPROFILE\.claude\projects\$projectSlug"
if (-not (Test-Path $jsonlDir)) {
    Write-Output '{"found":false,"error":"No conversations directory","dir":"'"$jsonlDir"'"}'
    exit 0
}

$files = Get-ChildItem -Path $jsonlDir -Filter "*.jsonl" -ErrorAction SilentlyContinue | Sort-Object LastWriteTime -Descending
if (-not $files -or $files.Count -eq 0) {
    Write-Output '{"found":false,"error":"No JSONL files found"}'
    exit 0
}

# Identify current session (most recently modified file)
$currentFile = $files[0]
$currentSessionId = $null

# Read first user event from current file to get its sessionId
$firstLines = Get-Content $currentFile.FullName -First 5
foreach ($line in $firstLines) {
    try {
        $o = $line | ConvertFrom-Json
        if ($o.type -eq "user" -and $o.sessionId) {
            $currentSessionId = $o.sessionId
            break
        }
    } catch {}
}

# Process all files
$results = @()
$allFound = $false

foreach ($file in $files) {
    $isCurrentSession = ($file.Name -eq $currentFile.Name)
    $lines = Get-Content $file.FullName -Encoding UTF8 -Tail $TailLines
    if (-not $lines) { continue }

    $events = @()
    foreach ($line in $lines) {
        try { $events += ($line | ConvertFrom-Json) } catch {}
    }

    # Get assistant events with actual text content
    $textMessages = @()
    foreach ($evt in $events) {
        if ($evt.type -ne "assistant") { continue }

        $textBlocks = @()
        $thinkBlocks = @()
        $toolNames = @()

        if ($evt.message.content) {
            foreach ($block in $evt.message.content) {
                if ($block.type -eq "text" -and $block.text) {
                    $textBlocks += $block.text
                }
                if ($block.type -eq "thinking" -and $block.thinking) {
                    $thinkBlocks += $block.thinking
                }
                if ($block.type -eq "tool_use") {
                    $toolNames += $block.name
                }
            }
        }

        $joinedText = ($textBlocks -join "`n").Trim()
        if ($joinedText.Length -lt 1) { continue }

        $msg = @{
            timestamp = $evt.timestamp
            text = if ($joinedText.Length -gt $MaxTextLength) { $joinedText.Substring(0, $MaxTextLength) + "..." } else { $joinedText }
            hasToolUse = ($toolNames.Count -gt 0)
            toolNames = @($toolNames | Select-Object -Unique)
        }
        if ($IncludeThinking) {
            $msg.thinking = ($thinkBlocks -join "`n")
        }
        $textMessages += $msg
    }

    if ($textMessages.Count -gt 0) { $allFound = $true }

    # Get last event timestamp and type for status
    $lastEvent = if ($events.Count -gt 0) { $events[-1] } else { $null }
    $isActive = ($lastEvent -and $lastEvent.type -eq "assistant" -and $isCurrentSession)

    $results += @{
        fileName = $file.Name
        isCurrentSession = $isCurrentSession
        lastModified = $file.LastWriteTime.ToString("o")
        sizeKB = [math]::Round($file.Length / 1KB, 1)
        messageCount = $textMessages.Count
        latestMessage = if ($textMessages.Count -gt 0) { $textMessages[-1] } else { $null }
        lastFew = @($textMessages | Select-Object -Last 3)
        isActive = $isActive
    }
}

# Build output: put non-current (VSCode) first
$vscodeResults = $results | Where-Object { -not $_.isCurrentSession } | Select-Object -First 2
$currentResult = $results | Where-Object { $_.isCurrentSession } | Select-Object -First 1

$output = @{
    found = $allFound
    otherSessions = @($vscodeResults)
    currentSession = $currentResult
    totalFiles = $files.Count
}

$output | ConvertTo-Json -Depth 6
