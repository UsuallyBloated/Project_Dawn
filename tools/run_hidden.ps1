# Runs a Godot tool script that needs a real window (a screenshot, a film)
# without showing that window or taking the keyboard from whatever is in
# front. A headless run draws nothing, and an ordinary run opens a window
# over the game someone may be playing on this machine; a window started
# hidden still renders, at its full size.
#
#   .\tools\run_hidden.ps1 tools/shot_windows.gd --out C:\shots --bank
#
# -Gpu <n> draws on that graphics card instead of the first (Godot's
# --gpu-index; 1 is the integrated chip on the dev machine), so a game being
# played keeps the big one. The run always gives way to other programs.
#
# Everything after the script's path goes to the script (after Godot's own
# "--"). The run's output is printed when it ends; the exit code is Godot's.
# -FixedFps gives a film its frame rate (Godot's --fixed-fps: each frame counts
# as that much game time, however long its picture takes to save):
#
#   .\tools\run_hidden.ps1 tools/film_vehicles.gd -FixedFps 60 --out C:\film
param(
    [Parameter(Mandatory = $true, Position = 0)][string]$Script,
    [Parameter(ValueFromRemainingArguments = $true)][string[]]$ToolArgs = @(),
    [string]$Project = '',
    [int]$Gpu = -1,
    [string]$Godot = 'F:\GODOT Engine\Godot_v4.4.1-stable_win64.exe\Godot_v4.4.1-stable_win64.exe',
    [int]$TimeoutSec = 600,
    [int]$FixedFps = 0
)

# Not a default in the block above: $PSScriptRoot is still empty there when
# the script is started with powershell -File.
if (-not $Project) { $Project = Split-Path $PSScriptRoot -Parent }

function Quote([string]$a) { if ($a -match '\s') { '"' + $a + '"' } else { $a } }

$log = Join-Path $env:TEMP ("godot_hidden_" + [guid]::NewGuid().ToString('N') + ".log")
$list = @('--path', (Quote $Project), '--log-file', (Quote $log))
if ($FixedFps -gt 0) { $list += @('--fixed-fps', "$FixedFps") }
$list += @('-s', (Quote $Script))
if ($Gpu -ge 0) { $list = @('--gpu-index', $Gpu) + $list }
if ($ToolArgs.Count -gt 0) { $list += '--'; $list += ($ToolArgs | ForEach-Object { Quote $_ }) }

$p = Start-Process -FilePath $Godot -ArgumentList $list -WindowStyle Hidden -PassThru
$p.PriorityClass = 'BelowNormal'
if (-not $p.WaitForExit($TimeoutSec * 1000)) {
    $p.Kill()
    Write-Output "run_hidden: stopped after $TimeoutSec s"
    if (Test-Path $log) { Get-Content $log | Select-Object -Last 30 }
    exit 124
}
if (Test-Path $log) { Get-Content $log; Remove-Item $log -Force }
exit $p.ExitCode
