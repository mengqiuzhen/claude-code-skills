$ErrorActionPreference = "Stop"

$csc = "C:\Windows\Microsoft.NET\Framework64\v4.0.30319\csc.exe"
if (-not (Test-Path $csc)) {
    Write-Output "ERROR: csc.exe not found at $csc"
    Write-Output "Ensure .NET Framework 4.x SDK is installed."
    exit 1
}

$srcDir = Join-Path $PSScriptRoot "..\src"
$toolsDir = Join-Path $PSScriptRoot "..\tools"
$uiaRefDir = "C:\Program Files\Reference Assemblies\Microsoft\Framework\v3.0"

if (-not (Test-Path $srcDir)) {
    Write-Output "ERROR: src directory not found at $srcDir"
    exit 1
}

New-Item -ItemType Directory -Path $toolsDir -Force | Out-Null

$success = $true

# 1. WindowFinder
Write-Output "Building WindowFinder..."
& $csc /platform:x64 /target:exe /nologo /out:"$toolsDir\VscBridge.Window.exe" "$srcDir\WindowFinder.cs"
if ($LASTEXITCODE -ne 0) { Write-Output "FAILED"; $success = $false }

# 2. SendKeysHelper
Write-Output "Building SendKeysHelper..."
& $csc /platform:x64 /target:exe /nologo /reference:System.Windows.Forms.dll /out:"$toolsDir\VscBridge.SendKeys.exe" "$srcDir\SendKeysHelper.cs"
if ($LASTEXITCODE -ne 0) { Write-Output "FAILED"; $success = $false }

# 3. UIAReader
Write-Output "Building UIAReader..."
if (Test-Path "$uiaRefDir\UIAutomationClient.dll") {
    & $csc /platform:x64 /target:exe /nologo /reference:"$uiaRefDir\UIAutomationClient.dll" /reference:"$uiaRefDir\UIAutomationTypes.dll" /out:"$toolsDir\VscBridge.UIA.exe" "$srcDir\UIAReader.cs"
    if ($LASTEXITCODE -ne 0) { Write-Output "FAILED"; $success = $false }
} else {
    Write-Output "SKIPPED: UIAutomation reference assemblies not found"
}

# 4. ClaudeWrapper (for cc-connect --replay-user-messages injection)
Write-Output "Building ClaudeWrapper..."
$wrapperDir = "E:\dev\npm-global\node_modules\@anthropic-ai\claude-code\bin"
if (Test-Path $wrapperDir) {
    $wrapperExe = Join-Path $wrapperDir "claude.exe"
    $realExe = Join-Path $wrapperDir "claude-real.exe"
    # If wrapper already exists as small exe, skip rename
    if ((Test-Path $wrapperExe) -and (Get-Item $wrapperExe).Length -gt 1MB) {
        Write-Output "  Backing up real Claude to claude-real.exe..."
        Rename-Item -Path $wrapperExe -NewName "claude-real.exe" -Force
    }
    if (-not (Test-Path $realExe)) {
        Write-Output "  WARNING: claude-real.exe not found. Make sure @anthropic-ai/claude-code is installed."
    } else {
        & $csc /platform:x64 /target:exe /nologo /out:$wrapperExe "$srcDir\ClaudeWrapper.cs"
        if ($LASTEXITCODE -ne 0) { Write-Output "  Wrapper compile FAILED"; $success = $false }
    }
} else {
    Write-Output "  SKIPPED: Claude npm dir not found"
}

if ($success) {
    Write-Output ""
    Write-Output "=== Build complete ==="
    Get-ChildItem $toolsDir -Filter "*.exe" | ForEach-Object {
        Write-Output "  $($_.Name) ($([math]::Round($_.Length/1KB,1)) KB)"
    }
    if (Test-Path $wrapperExe) {
        Write-Output "  ClaudeWrapper at $wrapperDir"
    }
} else {
    Write-Output ""
    Write-Output "=== Build completed with errors ==="
    exit 1
}
