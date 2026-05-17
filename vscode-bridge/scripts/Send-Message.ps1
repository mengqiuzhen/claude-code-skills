param(
    [Parameter(Mandatory=$true, Position=0)]
    [string]$Message,
    [switch]$Send,
    [string]$Filter = "Test",
    [string]$ToolsDir = $null
)

$ErrorActionPreference = "Stop"

if (-not $ToolsDir) {
    $ToolsDir = Join-Path $PSScriptRoot "..\tools"
}

$windowTool = Join-Path $ToolsDir "VscBridge.Window.exe"
$sendTool = Join-Path $ToolsDir "VscBridge.SendKeys.exe"

if (-not (Test-Path $windowTool)) {
    Write-Output "ERROR: Window.exe not found at $windowTool. Run Build-Tools.ps1 first."
    exit 1
}
if (-not (Test-Path $sendTool)) {
    Write-Output "ERROR: SendKeys.exe not found at $sendTool. Run Build-Tools.ps1 first."
    exit 1
}

# Step 1: Find VSCode window
$windowJson = & $windowTool "/filter:$Filter"
$window = $windowJson | ConvertFrom-Json

if (-not $window.found) {
    Write-Output '{"success":false,"error":"VSCode window not found","filter":"'"$Filter"'"}'
    exit 0
}

Write-Output "Found: $($window.title)"
Write-Output "PID: $($window.pid)"

# Step 2: Send the message
$sendArg = "/handle:$($window.handle)"
$textArg = "/text:$Message"

if ($Send) {
    $result = & $sendTool $sendArg $textArg "/send"
} else {
    $result = & $sendTool $sendArg $textArg
}

Write-Output $result
