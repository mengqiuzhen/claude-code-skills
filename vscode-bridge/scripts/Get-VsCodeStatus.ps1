param(
    [string]$ProjectPath = $null,
    [string]$Filter = "Test"
)

$ErrorActionPreference = "SilentlyContinue"

# Determine project slug
if (-not $ProjectPath) { $ProjectPath = (Get-Location).Path }
# Transform: E:\Projects\Vault\Test -> e--Projects-Vault-Test
$projectSlug = $ProjectPath -replace '^([A-Z]):\\', '$1--' -replace '\\', '-' -replace '/', '-'
$projectSlug = $projectSlug.Substring(0,1).ToLower() + $projectSlug.Substring(1)

$result = @{
    busy = $false
    method = "all-clear"
    details = @()
    windowFound = $false
    processRunning = $false
    lastActivity = $null
}

# --- Check 1: JSONL tail ---
$jsonlDir = "$env:USERPROFILE\.claude\projects\$projectSlug"
if (Test-Path $jsonlDir) {
    $files = Get-ChildItem -Path $jsonlDir -Filter "*.jsonl" | Sort-Object LastWriteTime -Descending
    if ($files -and $files.Count -gt 0) {
        $latest = $files[0]
        $result.lastActivity = $latest.LastWriteTime.ToString("o")

        try {
            $lines = Get-Content $latest.FullName -Tail 5
            if ($lines) {
                $lastLine = $lines[-1] | ConvertFrom-Json
                if ($lastLine.type -eq "assistant" -and $lastLine.entrypoint -eq "claude-vscode") {
                    $evtTime = [DateTime]::Parse($lastLine.timestamp, [System.Globalization.CultureInfo]::InvariantCulture, [System.Globalization.DateTimeStyles]::AdjustToUniversal)
                    $elapsed = [DateTime]::UtcNow - $evtTime
                    if ($elapsed.TotalSeconds -lt 60) {
                        $result.busy = $true
                        $result.method = "jsonl"
                        $result.details += "Assistant response in progress (${elapsed}s ago)"
                    }
                }
            }
        } catch { }

        # Check file lock
        try {
            $fs = [System.IO.File]::Open($latest.FullName, 'Open', 'Read', 'Read')
            $fs.Close()
        } catch {
            if (-not $result.busy) {
                $result.busy = $true
                $result.method = "file-lock"
                $result.details += "JSONL file is locked (being written)"
            }
        }
    }
}

# --- Check 2: Find VSCode window ---
$toolsDir = Join-Path $PSScriptRoot "..\tools"
$windowTool = Join-Path $toolsDir "VscBridge.Window.exe"
if (Test-Path $windowTool) {
    $windowJson = & $windowTool "/filter:$Filter" 2>$null
    if ($windowJson) {
        $window = $windowJson | ConvertFrom-Json
        if ($window.found) {
            $result.windowFound = $true
            $result.processRunning = $true

            # --- Check 3: CPU delta ---
            $proc = Get-Process -Id $window.pid -ErrorAction SilentlyContinue
            if ($proc) {
                $cpu1 = $proc.TotalProcessorTime.TotalMilliseconds
                Start-Sleep -Milliseconds 500
                $proc.Refresh()
                $cpu2 = $proc.TotalProcessorTime.TotalMilliseconds
                $delta = $cpu2 - $cpu1
                $result.details += "CPU delta: ${delta}ms over 500ms"
                if ($delta -gt 500 -and -not $result.busy) {
                    $result.busy = $true
                    $result.method = "cpu"
                    $result.details += "High CPU load detected"
                }
            }
        }
    }
}

# --- Check 4: Fallback process check ---
if (-not $result.windowFound) {
    $vsCodeProcs = Get-Process -Name "Code" -ErrorAction SilentlyContinue
    if ($vsCodeProcs) {
        $result.processRunning = $true
        $result.details += "VSCode process running but no matching window found"
    }
}

$result | ConvertTo-Json -Depth 3
