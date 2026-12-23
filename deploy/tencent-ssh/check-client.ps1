$ErrorActionPreference = "Continue"
$BridgePort = 16468
$SshHost = "43.129.80.106"
$SshPort = 22
$ok = $true

function Pass([string]$Message){ Write-Host ("[OK]   " + $Message) -ForegroundColor Green }
function Fail([string]$Message){ Write-Host ("[FAIL] " + $Message) -ForegroundColor Red; $script:ok = $false }
function Warn([string]$Message){ Write-Host ("[WARN] " + $Message) -ForegroundColor Yellow }

Write-Host "SAGI VOICE V1.9 fixed-channel check"
Write-Host ""

try {
  $tcp = Test-NetConnection -ComputerName 127.0.0.1 -Port 9880 -InformationLevel Quiet -WarningAction SilentlyContinue
  if($tcp){ Pass "GPT-SoVITS is listening on 127.0.0.1:9880" } else { Fail "GPT-SoVITS is not listening on 127.0.0.1:9880" }
} catch { Fail ("GPT-SoVITS port check failed: " + $_.Exception.Message) }

try {
  $r = Invoke-WebRequest -UseBasicParsing -Uri ("http://127.0.0.1:" + $BridgePort + "/api/engine-status") -TimeoutSec 3
  Pass ("SAGI GPT Bridge is reachable on 127.0.0.1:" + $BridgePort + " (HTTP " + [int]$r.StatusCode + ")")
  try {
    $data = $r.Content | ConvertFrom-Json
    if($data.gpt_sovits_configured -eq $true){ Pass "Bridge reports GPT-SoVITS configured" }
    elseif($null -ne $data.gpt_sovits_configured){ Warn "Bridge is reachable but GPT-SoVITS is not configured" }
  } catch {}
} catch {
  if($_.Exception.Response -and ([int]$_.Exception.Response.StatusCode -in @(401,403))){
    Pass ("SAGI GPT Bridge is reachable on 127.0.0.1:" + $BridgePort + " and requires access key")
  } else {
    Fail ("SAGI GPT Bridge is not reachable on 127.0.0.1:" + $BridgePort)
  }
}

$sshProc = Get-CimInstance Win32_Process -Filter "Name='ssh.exe'" -ErrorAction SilentlyContinue |
  Where-Object { $_.CommandLine -match "sagi-voice-tunnel" } |
  Select-Object -First 1
if($sshProc){ Pass ("OpenSSH tunnel process is running (PID " + $sshProc.ProcessId + ")") } else { Fail "OpenSSH tunnel process is not running" }

try {
  $conn = Get-NetTCPConnection -RemoteAddress $SshHost -RemotePort $SshPort -State Established -ErrorAction SilentlyContinue |
    Select-Object -First 1
  if($conn){ Pass ("SSH connection is established to " + $SshHost + ":" + $SshPort) } else { Fail ("No established SSH connection to " + $SshHost + ":" + $SshPort) }
} catch { Warn "Could not inspect TCP connection table" }

try {
  $r = Invoke-WebRequest -UseBasicParsing -Uri "https://voice.sagisports.cn/api/engine-status" -TimeoutSec 10
  Pass ("Fixed HTTPS route is reachable (HTTP " + [int]$r.StatusCode + ")")
} catch {
  if($_.Exception.Response -and ([int]$_.Exception.Response.StatusCode -in @(401,403))){
    Pass ("Fixed HTTPS route is reachable and requires access key (HTTP " + [int]$_.Exception.Response.StatusCode + ")")
  } else {
    Fail "https://voice.sagisports.cn/api/engine-status is not reachable through the fixed tunnel"
  }
}

Write-Host ""
if($ok){
  Write-Host "SAGI VOICE V1.9 fixed channel: PASS" -ForegroundColor Green
  exit 0
}
Write-Host "SAGI VOICE V1.9 fixed channel: FAIL" -ForegroundColor Red
Write-Host "Log: E:\SAGI\ssh-tunnel\logs\ssh-tunnel.log"
exit 1
