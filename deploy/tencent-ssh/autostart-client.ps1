$ErrorActionPreference = "Continue"
$Root = "E:\SAGI\ssh-tunnel"
$Start = Join-Path $Root "start-client.ps1"
$BridgeHost = "127.0.0.1"
$BridgePort = 16468

function Test-TcpPort {
  param([string]$HostName,[int]$Port)
  try {
    $client = New-Object System.Net.Sockets.TcpClient
    $async = $client.BeginConnect($HostName,$Port,$null,$null)
    $ok = $async.AsyncWaitHandle.WaitOne(1500,$false)
    if(-not $ok){ $client.Close(); return $false }
    $client.EndConnect($async)
    $client.Close()
    return $true
  } catch {
    try { $client.Close() } catch {}
    return $false
  }
}

while($true){
  $existing = Get-CimInstance Win32_Process -Filter "Name='ssh.exe'" -ErrorAction SilentlyContinue |
    Where-Object { $_.CommandLine -match "sagi-voice-tunnel" } |
    Select-Object -First 1
  if($existing){ exit 0 }

  if((Test-Path $Start) -and (Test-TcpPort -HostName $BridgeHost -Port $BridgePort)){
    try {
      & powershell.exe -NoProfile -ExecutionPolicy Bypass -File $Start
      exit $LASTEXITCODE
    } catch {}
  }

  Start-Sleep -Seconds 10
}
