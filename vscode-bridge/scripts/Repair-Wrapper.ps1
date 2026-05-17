# Repair Claude wrapper after npm update overwrites it
$ErrorActionPreference = "Stop"
$binDir = "E:\dev\npm-global\node_modules\@anthropic-ai\claude-code\bin"
$wrapper = Join-Path $binDir "claude.exe"
$real = Join-Path $binDir "claude-real.exe"

Write-Output "=== Repairing Claude wrapper ==="

# Check if wrapper is already in place (4KB = wrapper, 200MB+ = real)
if (Test-Path $wrapper) {
    $size = (Get-Item $wrapper).Length
    if ($size -lt 100KB) {
        Write-Output "Wrapper already in place ($([math]::Round($size/1KB,1)) KB). No repair needed."
        exit 0
    }
    Write-Output "Real Claude detected ($([math]::Round($size/1MB,1)) MB). Removing and reinstalling wrapper..."
    Remove-Item $wrapper -Force
} else {
    Write-Output "claude.exe not found. Checking claude-real.exe..."
    if (-not (Test-Path $real)) {
        Write-Output "ERROR: Neither claude.exe nor claude-real.exe found at $binDir"
        Write-Output "Run: npm install -g @anthropic-ai/claude-code first"
        exit 1
    }
}

# Rename current exe to claude-real.exe (if it was updated)
if (Test-Path $wrapper) {
    Rename-Item -Path $wrapper -NewName "claude-real.exe" -Force
} elseif (-not (Test-Path $real)) {
    Write-Output "ERROR: No Claude binary found"
    exit 1
}

# Compile wrapper
$src = Join-Path (Split-Path $PSScriptRoot -Parent) "src\ClaudeWrapper.cs"
$csc = "C:\Windows\Microsoft.NET\Framework64\v4.0.30319\csc.exe"
& $csc /platform:x64 /target:exe /nologo /out:$wrapper $src

if ($LASTEXITCODE -ne 0) { Write-Output "Compile failed"; exit 1 }

Write-Output "=== Repaired ==="
Write-Output "  claude-real.exe : $([math]::Round((Get-Item $real).Length/1MB,1)) MB"
Write-Output "  claude.exe      : $([math]::Round((Get-Item $wrapper).Length/1KB,1)) KB (wrapper)"
Write-Output ""
Write-Output "Restart cc-connect for changes to take effect:"
Write-Output "  Get-Process *cc-connect* | Stop-Process -Force"
Write-Output "  Start-Process '`$env:LOCALAPPDATA\cc-connect-bin\cc-connect.exe'"
