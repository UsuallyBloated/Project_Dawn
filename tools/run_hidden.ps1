# Runs a Godot tool script that needs a real window (a screenshot, a film)
# without showing that window or taking the keyboard from whatever is in
# front. A headless run draws nothing, and an ordinary run opens a window
# over the game someone may be playing on this machine; a window started
# hidden still renders, at its full size.
#
#   .\tools\run_hidden.ps1 tools/shot_windows.gd --out C:\shots --bank
#
# Everything after the script's path goes to the script (after Godot's own
# "--"). The run's output is printed when it ends; the exit code is Godot's.
param(
    [Parameter(Mandatory = $true, Position = 0)][string]$Script,
    [Parameter(ValueFromRemainingArguments = $true)][string[]]$ToolArgs = @(),
    [string]$Project = (Split-Path $PSScriptRoot -Parent),
    [string]$Godot = 'F:\GODOT Engine\Godot_v4.4.1-stable_win64.exe\Godot_v4.4.1-stable_win64.exe',
    [int]$TimeoutSec = 600
)

function Quote([string]$a) { if ($a -match '\s') { '"' + $a + '"' } else { $a } }

$log = Join-Path $env:TEMP ("godot_hidden_" + [guid]::NewGuid().ToString('N') + ".log")
$list = @('--path', (Quote $Project), '--log-file', (Quote $log), '-s', (Quote $Script))
if ($ToolArgs.Count -gt 0) { $list += '--'; $list += ($ToolArgs | ForEach-Object { Quote $_ }) }

$p = Start-Process -FilePath $Godot -ArgumentList $list -WindowStyle Hidden -PassThru
if (-not $p.WaitForExit($TimeoutSec * 1000)) {
    $p.Kill()
    Write-Output "run_hidden: stopped after $TimeoutSec s"
    if (Test-Path $log) { Get-Content $log | Select-Object -Last 30 }
    exit 124
}
if (Test-Path $log) { Get-Content $log; Remove-Item $log -Force }
exit $p.ExitCode
