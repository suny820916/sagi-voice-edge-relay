param([switch]$Rollback)
$ErrorActionPreference = "Stop"
$root = 'E:\SAGI\ssh-tunnel'
$target = Join-Path $root 'start-client.ps1'
if (-not (Test-Path -LiteralPath $target -PathType Leaf)) { throw 'Existing SAGI start-client.ps1 not found. No changes made.' }
$from = if ($Rollback) {16469} else {16468}
$to = if ($Rollback) {16468} else {16469}
if (-not $Rollback) {
  try {
    $r = Invoke-WebRequest -UseBasicParsing -Uri 'http://127.0.0.1:16469/api/engine-status' -TimeoutSec 4
    if ([int]$r.StatusCode -ne 200) { throw 'Gateway status failed' }
  } catch {
    $code = if ($_.Exception.Response) {[int]$_.Exception.Response.StatusCode} else {0}
    if ($code -notin @(401,403)) { throw 'Documentary gateway is not running on 16469. Nothing changed.' }
  }
}
$old = [IO.File]::ReadAllText($target)
$needle = '(?m)^\$BridgePort\s*=\s*' + $from + '\s*$'
if ([regex]::Matches($old,$needle).Count -ne 1) { throw 'Existing script has different configuration. Stopped without changes.' }
$confirm = Read-Host "Change only local tunnel target $from to $to and reconnect? type YES"
if ($confirm -cne 'YES') { Write-Host 'Cancelled; no changes.'; exit 0 }
$backup = "$target.backup-$(Get-Date -Format 'yyyyMMdd-HHmmssfff')"
Copy-Item -LiteralPath $target -Destination $backup
$new = [regex]::Replace($old,$needle,('$BridgePort = '+$to))
[IO.File]::WriteAllText($target,$new,(New-Object Text.UTF8Encoding($false)))
try {
  & $target
  if (-not $?) { throw "Reconnect failed" }
  Write-Host 'Reconnect requested. Check both existing voice and new voice on the phone. No key or cloud configuration changed.'
} catch {
  Copy-Item -LiteralPath $backup -Destination $target -Force
  Write-Warning 'Reconnect failed; restored old start-client.ps1, attempting old route.'
  & $target
  throw
}
