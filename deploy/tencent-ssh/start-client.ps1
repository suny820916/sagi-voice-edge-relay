param(
  [switch]$WaitForBridge
)

$ErrorActionPreference = "Stop"
$Root = "E:\SAGI\ssh-tunnel"
$Key = Join-Path $Root "sagi_tunnel_ed25519"
$InfoUrl = "https://voice.sagisports.cn/tunnel-info.json"
$Config = Join-Path $Root "ssh_config"
$KnownHosts = Join-Path $Root "known_hosts"
$Loop = Join-Path $Root "RUN_SAGI_SSH_TUNNEL.ps1"
$LogDir = Join-Path $Root "logs"
$BridgePort = 16468

function Test-SagiBridge {
  try {
    $r = Invoke-WebRequest -UseBasicParsing -Uri ("http://127.0.0.1:" + $BridgePort + "/api/engine-status") -TimeoutSec 2
    return ([int]$r.StatusCode -ge 200 -and [int]$r.StatusCode -lt 500)
  } catch {
    if($_.Exception.Response){
      $code = [int]$_.Exception.Response.StatusCode
      if($code -in @(401,403)){ return $true }
    }
    return $false
  }
}

New-Item -ItemType Directory -Force -Path $Root | Out-Null
New-Item -ItemType Directory -Force -Path $LogDir | Out-Null

if(-not (Test-Path $Key)){ throw "SAGI SSH private key not found. Run prepare-client first." }

Write-Host "[1/6] Loading Tencent tunnel info..."
$info = Invoke-RestMethod -Uri $InfoUrl -TimeoutSec 15
if(-not $info.ssh_host -or -not $info.remote_bind -or -not $info.host_fingerprint){ throw "Tunnel info is incomplete." }

Write-Host "[2/6] Verifying Tencent SSH host key from HTTPS..."
if(-not $info.host_public_key){ throw "Tencent tunnel info does not include host_public_key. Update server tunnel-info first." }
$hostKeyFile = Join-Path $env:TEMP "sagi_ssh_host_key.pub"
Set-Content -Path $hostKeyFile -Value $info.host_public_key -Encoding ASCII
$fpLine = & ssh-keygen.exe -lf $hostKeyFile -E sha256
$actualFp = ($fpLine -split "\s+")[1]
if($actualFp -ne $info.host_fingerprint){ throw ("SSH host fingerprint mismatch. Expected " + $info.host_fingerprint + ", got " + $actualFp) }
$knownHostName = if([int]$info.ssh_port -eq 22){ [string]$info.ssh_host } else { "[" + $info.ssh_host + "]:" + $info.ssh_port }
Set-Content -Path $KnownHosts -Value ($knownHostName + " " + $info.host_public_key) -Encoding ASCII

Write-Host ("[3/6] Checking fixed SAGI GPT Bridge on 127.0.0.1:" + $BridgePort + "...")
if($WaitForBridge){
  while(-not (Test-SagiBridge)){
    Write-Host ("Bridge is not ready on port " + $BridgePort + "; waiting 10 seconds...")
    Start-Sleep -Seconds 10
  }
} elseif(-not (Test-SagiBridge)){
  throw ("SAGI GPT Bridge not found on 127.0.0.1:" + $BridgePort + ". Keep GPT-SoVITS and SAGI GPT Bridge running.")
}
Write-Host ("Bridge port: " + $BridgePort)

Write-Host "[4/6] Writing strict SSH config..."
$keyUnix = $Key.Replace("\","/")
$knownUnix = $KnownHosts.Replace("\","/")
$cfg = @"
Host sagi-voice-tunnel
    HostName $($info.ssh_host)
    Port $($info.ssh_port)
    User $($info.ssh_user)
    IdentityFile $keyUnix
    IdentitiesOnly yes
    BatchMode yes
    StrictHostKeyChecking yes
    UserKnownHostsFile $knownUnix
    ConnectTimeout 10
    ServerAliveInterval 20
    ServerAliveCountMax 3
    TCPKeepAlive yes
    ExitOnForwardFailure yes
    RequestTTY no
    RemoteForward $($info.remote_bind):$($info.remote_port) 127.0.0.1:$BridgePort
"@
Set-Content -Path $Config -Value $cfg -Encoding ASCII

Write-Host "[5/6] Starting persistent SSH reverse tunnel..."
$logFile = Join-Path $LogDir "ssh-tunnel.log"
$loopBody = @"
`$ErrorActionPreference = "Continue"
`$Log = "$logFile"
while(`$true){
  try {
    if((Test-Path `$Log) -and (Get-Item `$Log).Length -gt 5242880){
      Move-Item -Force `$Log (`$Log + ".old")
    }
    Add-Content -Path `$Log -Value ((Get-Date -Format "yyyy-MM-dd HH:mm:ss") + " starting ssh tunnel")
    & "$env:WINDIR\System32\OpenSSH\ssh.exe" -F "$Config" -N -T sagi-voice-tunnel *>> `$Log
    Add-Content -Path `$Log -Value ((Get-Date -Format "yyyy-MM-dd HH:mm:ss") + " ssh exited code=" + `$LASTEXITCODE)
  } catch {
    Add-Content -Path `$Log -Value ((Get-Date -Format "yyyy-MM-dd HH:mm:ss") + " ssh loop error: " + `$_.Exception.Message)
  }
  Start-Sleep -Seconds 5
}
"@
Set-Content -Path $Loop -Value $loopBody -Encoding ASCII

Get-CimInstance Win32_Process -Filter "Name='ssh.exe'" -ErrorAction SilentlyContinue |
  Where-Object { $_.CommandLine -match "sagi-voice-tunnel" } |
  ForEach-Object { Stop-Process -Id $_.ProcessId -Force -ErrorAction SilentlyContinue }
Get-CimInstance Win32_Process -Filter "Name='powershell.exe'" -ErrorAction SilentlyContinue |
  Where-Object { $_.CommandLine -match "RUN_SAGI_SSH_TUNNEL.ps1" -and $_.ProcessId -ne $PID } |
  ForEach-Object { Stop-Process -Id $_.ProcessId -Force -ErrorAction SilentlyContinue }

Start-Process powershell.exe -ArgumentList "-NoProfile","-ExecutionPolicy","Bypass","-File",$Loop -WindowStyle Minimized
Start-Sleep -Seconds 5

Write-Host "[6/6] Checking fixed HTTPS endpoint..."
try {
  $r = Invoke-WebRequest -UseBasicParsing -Uri "https://voice.sagisports.cn/api/engine-status" -TimeoutSec 10
  Write-Host ("HTTP " + [int]$r.StatusCode + " - SSH tunnel connected") -ForegroundColor Green
} catch {
  if($_.Exception.Response){
    $code = [int]$_.Exception.Response.StatusCode
    if($code -in @(401,403)){
      Write-Host ("HTTP " + $code + " - SSH tunnel connected; Bridge requires access key") -ForegroundColor Green
    } else { throw }
  } else { throw }
}

Write-Host ""
Write-Host "Mobile URL: https://voice.sagisports.cn" -ForegroundColor Cyan
Write-Host "Tunnel log: E:\SAGI\ssh-tunnel\logs\ssh-tunnel.log"
Write-Host "Keep GPT-SoVITS and SAGI GPT Bridge running. The SSH tunnel will reconnect automatically."
