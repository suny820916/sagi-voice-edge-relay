$ErrorActionPreference = "Stop"
$Root = "E:\SAGI\ssh-tunnel"
$PinnedCommit = "fcc4a1b4a9ccb13018ba068370c531ba9b065cf8"
$Base = "https://raw.githubusercontent.com/suny820916/sagi-voice-edge-relay/" + $PinnedCommit + "/deploy/tencent-ssh"
$Files = @(
  "start-client.ps1",
  "autostart-client.ps1",
  "check-client.ps1",
  "install-autostart.ps1",
  "stop-client.ps1"
)

New-Item -ItemType Directory -Force -Path $Root | Out-Null

Write-Host "Updating existing SAGI VOICE V1.9 fixed-channel client..."
Write-Host "SSH key, ssh_config and known_hosts will be preserved."

foreach($file in $Files){
  $uri = $Base + "/" + $file
  $tmp = Join-Path $env:TEMP ("sagi-voice-" + $file)
  Invoke-WebRequest -UseBasicParsing -Uri $uri -OutFile $tmp -TimeoutSec 20
  if(-not (Test-Path $tmp) -or (Get-Item $tmp).Length -lt 20){ throw ("Download failed: " + $file) }
  Move-Item -Force $tmp (Join-Path $Root $file)
  Write-Host ("Updated: " + $file)
}

& powershell.exe -NoProfile -ExecutionPolicy Bypass -File (Join-Path $Root "install-autostart.ps1")
if($LASTEXITCODE -ne 0){ throw "Failed to install SAGI VOICE tunnel auto-start task." }

$bridgeReady = $false
try {
  $bridgeReady = Test-NetConnection -ComputerName 127.0.0.1 -Port 16468 -InformationLevel Quiet -WarningAction SilentlyContinue
} catch {}

if($bridgeReady){
  & powershell.exe -NoProfile -ExecutionPolicy Bypass -File (Join-Path $Root "start-client.ps1")
  if($LASTEXITCODE -ne 0){ throw "Fixed OpenSSH tunnel restart failed." }
  & powershell.exe -NoProfile -ExecutionPolicy Bypass -File (Join-Path $Root "check-client.ps1")
  exit $LASTEXITCODE
}

Write-Host "Bridge 16468 is not running yet." -ForegroundColor Yellow
Write-Host "The logon task is installed and will wait for Bridge, then restore the Tencent OpenSSH tunnel automatically."
Write-Host "No Tencent server redeploy was performed. n8n and V1.8 Edge were not changed."
exit 0
