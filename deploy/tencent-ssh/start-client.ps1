$ErrorActionPreference = "Stop"
$Root = "E:\SAGI\ssh-tunnel"
$Key = Join-Path $Root "sagi_tunnel_ed25519"
$InfoUrl = "https://voice.sagisports.cn/tunnel-info.json"
$Config = Join-Path $Root "ssh_config"
$KnownHosts = Join-Path $Root "known_hosts"
$Loop = Join-Path $Root "RUN_SAGI_SSH_TUNNEL.ps1"

if(-not (Test-Path $Key)){ throw "未找到 SAGI SSH 私钥。请先运行 prepare-client.ps1" }

Write-Host "[1/6] 读取腾讯云隧道信息..."
$info = Invoke-RestMethod -Uri $InfoUrl -TimeoutSec 15
if(-not $info.ssh_host -or -not $info.remote_bind -or -not $info.host_fingerprint){ throw "隧道信息不完整" }

Write-Host "[2/6] 验证腾讯云 SSH 主机指纹..."
$scan = Join-Path $env:TEMP "sagi_ssh_keyscan.txt"
& ssh-keyscan.exe -T 10 -p $info.ssh_port -t ed25519 $info.ssh_host 2>$null | Set-Content -Encoding ascii $scan
if(-not (Test-Path $scan) -or (Get-Item $scan).Length -eq 0){ throw "无法读取腾讯云 SSH 主机公钥" }
$fpLine = & ssh-keygen.exe -lf $scan -E sha256
$actualFp = ($fpLine -split "\s+")[1]
if($actualFp -ne $info.host_fingerprint){ throw "SSH 主机指纹不匹配，停止连接。期望 $($info.host_fingerprint)，实际 $actualFp" }
Copy-Item $scan $KnownHosts -Force

Write-Host "[3/6] 自动寻找 SAGI GPT Bridge..."
$ports = Get-NetTCPConnection -State Listen -ErrorAction SilentlyContinue |
  Where-Object { $_.LocalAddress -in @("127.0.0.1","0.0.0.0","::","::1") } |
  Select-Object -ExpandProperty LocalPort -Unique | Sort-Object
$bridgePort = $null
foreach($p in $ports){
  if($p -eq 9880){ continue }
  try {
    $r=Invoke-WebRequest -UseBasicParsing -Uri ("http://127.0.0.1:"+$p+"/api/engine-status") -TimeoutSec 2
    if($r.Content -match "gpt_sovits|GPT-SoVITS"){ $bridgePort=[int]$p; break }
  } catch {
    if($_.Exception.Response){
      $code=[int]$_.Exception.Response.StatusCode
      if($code -in @(401,403)){ $bridgePort=[int]$p; break }
    }
  }
}
if(-not $bridgePort){ throw "没有找到 SAGI GPT Bridge。请确认 GPT-SoVITS 和 SAGI GPT Bridge 都在运行。" }
Write-Host ("Bridge 端口：" + $bridgePort)

Write-Host "[4/6] 写入严格 SSH 配置..."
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
[IO.File]::WriteAllText($Config,$cfg,[Text.UTF8Encoding]::new($false))

Write-Host "[5/6] 创建自动重连脚本..."
$loopBody = @"
`$ErrorActionPreference = "Continue"
while(`$true){
  & "$env:WINDIR\System32\OpenSSH\ssh.exe" -F "$Config" -N -T sagi-voice-tunnel
  Start-Sleep -Seconds 5
}
"@
[IO.File]::WriteAllText($Loop,$loopBody,[Text.UTF8Encoding]::new($false))

Get-CimInstance Win32_Process -Filter "Name='ssh.exe'" -ErrorAction SilentlyContinue |
  Where-Object { $_.CommandLine -match "sagi-voice-tunnel" } |
  ForEach-Object { Stop-Process -Id $_.ProcessId -Force -ErrorAction SilentlyContinue }
Start-Process powershell.exe -ArgumentList "-NoProfile","-ExecutionPolicy","Bypass","-File",$Loop -WindowStyle Minimized
Start-Sleep -Seconds 4

Write-Host "[6/6] 检查固定 HTTPS..."
try {
  $r=Invoke-WebRequest -UseBasicParsing -Uri "https://voice.sagisports.cn/api/engine-status" -TimeoutSec 10
  Write-Host ("HTTP " + [int]$r.StatusCode + " · SSH 隧道已连通") -ForegroundColor Green
} catch {
  if($_.Exception.Response){
    $code=[int]$_.Exception.Response.StatusCode
    if($code -in @(401,403)){ Write-Host ("HTTP " + $code + " · SSH 隧道已连通，Bridge 正在要求访问码") -ForegroundColor Green }
    else { throw }
  } else { throw }
}
Write-Host ""
Write-Host "固定手机地址：https://voice.sagisports.cn" -ForegroundColor Cyan
Write-Host "电脑端：GPT-SoVITS + SAGI GPT Bridge + 此 SSH 隧道必须保持运行。"
