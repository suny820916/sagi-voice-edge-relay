$ErrorActionPreference = "Stop"
$Root = "E:\SAGI\ssh-tunnel"
$Key = Join-Path $Root "sagi_tunnel_ed25519"
$InfoUrl = "https://voice.sagisports.cn/tunnel-info.json"
$Config = Join-Path $Root "ssh_config"
$KnownHosts = Join-Path $Root "known_hosts"
$Loop = Join-Path $Root "RUN_SAGI_SSH_TUNNEL.ps1"

if(-not (Test-Path $Key)){ throw "SAGI SSH private key not found. Run prepare-client first." }

Write-Host "[1/6] Loading Tencent tunnel info..."
$info = Invoke-RestMethod -Uri $InfoUrl -TimeoutSec 15
if(-not $info.ssh_host -or -not $info.remote_bind -or -not $info.host_fingerprint){ throw "Tunnel info is incomplete." }

Write-Host "[2/6] Verifying Tencent SSH host fingerprint..."
$scan = Join-Path $env:TEMP "sagi_ssh_keyscan.txt"
$scanErr = Join-Path $env:TEMP "sagi_ssh_keyscan.err"
Remove-Item $scan,$scanErr -Force -ErrorAction SilentlyContinue
$proc = Start-Process -FilePath "ssh-keyscan.exe" -ArgumentList @("-T","10","-p",[string]$info.ssh_port,"-t","ed25519",[string]$info.ssh_host) -NoNewWindow -Wait -PassThru -RedirectStandardOutput $scan -RedirectStandardError $scanErr
if(-not (Test-Path $scan) -or (Get-Item $scan).Length -eq 0){ throw "Unable to read Tencent SSH host key." }
$fpLine = & ssh-keygen.exe -lf $scan -E sha256
$actualFp = ($fpLine -split "\s+")[1]
if($actualFp -ne $info.host_fingerprint){ throw ("SSH host fingerprint mismatch. Expected " + $info.host_fingerprint + ", got " + $actualFp) }
Copy-Item $scan $KnownHosts -Force

Write-Host "[3/6] Detecting SAGI GPT Bridge..."
$ports = Get-NetTCPConnection -State Listen -ErrorAction SilentlyContinue |
  Where-Object { $_.LocalAddress -in @("127.0.0.1","0.0.0.0","::","::1") } |
  Select-Object -ExpandProperty LocalPort -Unique | Sort-Object
$bridgePort = $null
foreach($p in $ports){
  if($p -eq 9880){ continue }
  try {
    $r = Invoke-WebRequest -UseBasicParsing -Uri ("http://127.0.0.1:" + $p + "/api/engine-status") -TimeoutSec 2
    if($r.Content -match "gpt_sovits|GPT-SoVITS"){ $bridgePort = [int]$p; break }
  } catch {
    if($_.Exception.Response){
      $code = [int]$_.Exception.Response.StatusCode
      if($code -in @(401,403)){ $bridgePort = [int]$p; break }
    }
  }
}
if(-not $bridgePort){ throw "SAGI GPT Bridge not found. Keep GPT-SoVITS and SAGI GPT Bridge running." }
Write-Host ("Bridge port: " + $bridgePort)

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
    ServerAliveInterval 20
    ServerAliveCountMax 3
    ExitOnForwardFailure yes
    RequestTTY no
    RemoteForward $($info.remote_bind):$($info.remote_port) 127.0.0.1:$bridgePort
"@
Set-Content -Path $Config -Value $cfg -Encoding ASCII

Write-Host "[5/6] Starting persistent SSH reverse tunnel..."
$loopBody = @"
`$ErrorActionPreference = "Continue"
while(`$true){
  & "$env:WINDIR\System32\OpenSSH\ssh.exe" -F "$Config" -N -T sagi-voice-tunnel
  Start-Sleep -Seconds 5
}
"@
Set-Content -Path $Loop -Value $loopBody -Encoding ASCII

Get-CimInstance Win32_Process -Filter "Name='ssh.exe'" -ErrorAction SilentlyContinue |
  Where-Object { $_.CommandLine -match "sagi-voice-tunnel" } |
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
Write-Host "Keep GPT-SoVITS, SAGI GPT Bridge and this SSH tunnel running."
