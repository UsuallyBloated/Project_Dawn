# Runs every probe in tools/ (tools/probe_*.gd) and prints the ones that failed.
# Exit code 1 if any did. check_all.ps1 does the same for the checks; a probe
# plays a piece of the game for seconds of its own time, so they run several at
# once here, on a clock of 60 frames a second that does not wait for the real one.
#
# Usage, from the client repo root:
#   .\tools\probe_all.ps1
#   .\tools\probe_all.ps1 -Only stairs     # the ones with "stairs" in their name

[CmdletBinding()]
param(
    [string]$Only = "",
    [int]$AtOnce = 8,
    [int]$TimeoutSec = 280,
    [string]$Godot = "F:\GODOT Engine\Godot_v4.4.1-stable_win64.exe\Godot_v4.4.1-stable_win64_console.exe"
)

# These measure against the real clock, so they run on it, one at a time and
# last: beside other work they come late and fail.
$realTime = @("probe_feet_on_slopes", "probe_pose_relay", "probe_remote_interpolation",
    "probe_overlays", "probe_target_leaves", "probe_vehicles", "probe_launcher")

$root = Split-Path -Parent $PSScriptRoot
$names = Get-ChildItem -Path $PSScriptRoot -Filter "probe_*.gd" | ForEach-Object { $_.BaseName } |
    Where-Object { $_ -like "*$Only*" }
if (-not $names) {
    Write-Host "No probes match."
    exit 1
}
$logs = Join-Path $env:TEMP ("pd_probes_" + [guid]::NewGuid().ToString("N"))
New-Item -ItemType Directory -Path $logs | Out-Null

function Start-Probe([string]$name) {
    $list = @("--headless", "--path", "`"$root`"")
    if ($realTime -notcontains $name) { $list += @("--fixed-fps", "60") }
    $list += @("-s", "tools/$name.gd")
    $out = Join-Path $logs "$name.txt"
    $process = Start-Process -FilePath $Godot -ArgumentList $list -NoNewWindow -PassThru `
        -RedirectStandardOutput $out -RedirectStandardError "$out.err"
    # Windows PowerShell keeps no exit code for a process whose handle nobody asked for.
    $null = $process.Handle
    [pscustomobject]@{ Name = $name; Process = $process; Out = $out; Started = Get-Date }
}

$failed = @()
$running = @()
$waiting = [System.Collections.Queue]::new()
$names | Where-Object { $realTime -notcontains $_ } | ForEach-Object { $waiting.Enqueue($_) }
$last = @($names | Where-Object { $realTime -contains $_ })

while ($waiting.Count -gt 0 -or $running.Count -gt 0 -or $last.Count -gt 0) {
    while ($waiting.Count -gt 0 -and $running.Count -lt $AtOnce) { $running += Start-Probe $waiting.Dequeue() }
    if ($running.Count -eq 0) {
        $running += Start-Probe $last[0]
        $last = @($last | Select-Object -Skip 1)
    }
    Start-Sleep -Milliseconds 200
    $still = @()
    foreach ($run in $running) {
        $late = ((Get-Date) - $run.Started).TotalSeconds -gt $TimeoutSec
        if (-not $run.Process.HasExited -and -not $late) { $still += $run; continue }
        if (-not $run.Process.HasExited) { $run.Process.Kill(); $run.Process.WaitForExit() }
        $lines = @(Get-Content $run.Out, "$($run.Out).err" -ErrorAction SilentlyContinue)
        $bad = @($lines | Where-Object { $_ -match "^FAIL" })
        if ($late -or $run.Process.ExitCode -ne 0 -or $bad.Count -gt 0) {
            $why = if ($late) { "still running after $TimeoutSec s" } else { "exit $($run.Process.ExitCode)" }
            Write-Host ("FAIL  {0}  ({1})" -f $run.Name, $why)
            $(if ($bad.Count -gt 0) { $bad } else { $lines | Select-Object -Last 15 }) | ForEach-Object { Write-Host "      $_" }
            $failed += $run.Name
        }
    }
    $running = $still
}
Remove-Item $logs -Recurse -Force

Write-Host ""
if ($failed.Count -gt 0) {
    Write-Host ("{0} of {1} probes failed: {2}" -f $failed.Count, @($names).Count, ($failed -join ", "))
    exit 1
}
Write-Host ("All {0} probes passed." -f @($names).Count)
exit 0
