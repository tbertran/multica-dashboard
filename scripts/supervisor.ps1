# Keeps the dashboard server alive. Task Scheduler's own "restart on failure"
# does not reliably fire for a logon-triggered task (verified: killing the
# server left it dead for 75+ seconds with the task back in "Ready" state) —
# so this polls the port itself and relaunches whenever nothing answers.
$appDir = Split-Path -Parent $PSScriptRoot
$port = 4175
$node = (Get-Command node -ErrorAction Stop).Source
# A child that is alive but not listening this long is stuck, not starting: on 2026-12-01 a restart's
# process.exit() hung with the port already closed, and waiting on it kept the dashboard down for good.
$startGraceSeconds = 60

$current = $null
$startedAt = $null

while ($true) {
    $listening = Get-NetTCPConnection -LocalPort $port -State Listen -ErrorAction SilentlyContinue
    if (-not $listening) {
        if ($current -and -not $current.HasExited -and ((Get-Date) - $startedAt).TotalSeconds -ge $startGraceSeconds) {
            Stop-Process -Id $current.Id -Force -ErrorAction SilentlyContinue
            $current.WaitForExit(5000) | Out-Null
        }
        if (-not $current -or $current.HasExited) {
            $current = Start-Process -FilePath $node -ArgumentList "src\server.js" -WorkingDirectory $appDir -WindowStyle Hidden -PassThru
            $startedAt = Get-Date
        }
    }
    Start-Sleep -Seconds 15
}
