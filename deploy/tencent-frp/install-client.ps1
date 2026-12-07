param(
  [string]$ServerAddr = "43.129.80.106",
  [string]$Domain = "voice.sagisports.cn"
)

$ErrorActionPreference = "Stop"
$Root = "E:\SAGI\frp"
$Version = "0.72.0"
$Zip = Join-Path $Root ("frp_" + $Version + ".zip")
$Url = "https://github.com/fatedier/frp/releases/download/v" + $Version + "/frp_" + $Version + "_windows_amd64.zip"
$ExpectedSha256 = "5197c1b69564089cdc229fc1260a0e25db1e722b1b7db45fe1542c3c43edf9ae"

New-Item -ItemType Directory -Force -Path $Root | Out-Null

Write-Host "[1/6] 检查 SAGI GPT Bridge 端口..."
$ports = Get-NetTCPConnection -State Listen -ErrorAction SilentlyContinue |
  Where-Object { $_.LocalAddress -in @("127.0.0.1","0.0.0.0","::","::1") } |
  Select-Object -ExpandProperty LocalPort -Unique |
  Sort-Object

$bridgePort = $null
foreach($p in $ports){
  if($p -eq 9880){ continue }
  try {
    $r = Invoke-WebRequest -UseBasicParsing -Uri ("http://127.0.0.1:" + $p + "/api/engine-status") -TimeoutSec 2
    if($r.Content -match "gpt_sovits|GPT-SoVITS|engine-status"){
      $bridgePort = [int]$p
      break
    }
  } catch {
    if($_.Exception.Response -and [int]$_.Exception.Response.StatusCode -in @(401,403)){
      $bridgePort = [int]$p
      break
    }
  }
}
if(-not $bridgePort){
  throw "未自动找到 SAGI GPT Bridge。请确认 Bridge 正在运行后再执行。不会扫描或暴露 GPT-SoVITS 9880。"
}
Write-Host ("Bridge 端口: " + $bridgePort)

Write-Host "[2/6] 获取 FRP v$Version..."
if(-not (Test-Path $Zip)){
  Invoke-WebRequest -UseBasicParsing -Uri $Url -OutFile $Zip
}
$sha = (Get-FileHash -Algorithm SHA256 $Zip).Hash.ToLower()
if($sha -ne $ExpectedSha256){ throw ("FRP 下载校验失败：" + $sha) }

$Extract = Join-Path $Root "package"
if(Test-Path $Extract){ Remove-Item $Extract -Recurse -Force }
Expand-Archive -Path $Zip -DestinationPath $Extract -Force
$pkg = Get-ChildItem $Extract -Directory | Select-Object -First 1
Copy-Item (Join-Path $pkg.FullName "frpc.exe") (Join-Path $Root "frpc.exe") -Force

Write-Host "[3/6] 写入 FRP token..."
$tokenPath = Join-Path $Root "frp_token.txt"
if(-not (Test-Path $tokenPath)){
  $secure = Read-Host "粘贴腾讯云安装脚本显示的 FRP_TOKEN" -AsSecureString
  $ptr = [Runtime.InteropServices.Marshal]::SecureStringToBSTR($secure)
  try { $token = [Runtime.InteropServices.Marshal]::PtrToStringBSTR($ptr) }
  finally { [Runtime.InteropServices.Marshal]::ZeroFreeBSTR($ptr) }
  if([string]::IsNullOrWhiteSpace($token)){ throw "Token 为空" }
  [IO.File]::WriteAllText($tokenPath,$token.Trim(),[Text.UTF8Encoding]::new($false))
}

Write-Host "[4/6] 写入 frpc.toml..."
$config = @"
serverAddr = "$ServerAddr"
serverPort = 7000

auth.method = "token"
auth.tokenSource.type = "file"
auth.tokenSource.file.path = "E:/SAGI/frp/frp_token.txt"

transport.tls.enable = true

webServer.addr = "127.0.0.1"
webServer.port = 7400

[[proxies]]
name = "sagi-gpt-bridge"
type = "http"
localIP = "127.0.0.1"
localPort = $bridgePort
customDomains = ["$Domain"]

healthCheck.type = "tcp"
healthCheck.intervalSeconds = 10
healthCheck.timeoutSeconds = 5
healthCheck.maxFailed = 3
"@
$configPath = Join-Path $Root "frpc.toml"
[IO.File]::WriteAllText($configPath,$config,[Text.UTF8Encoding]::new($false))

Write-Host "[5/6] 校验配置..."
& (Join-Path $Root "frpc.exe") verify -c $configPath
if($LASTEXITCODE -ne 0){ throw "frpc 配置校验失败" }

$cmd = "@echo off`r`ncd /d E:\SAGI\frp`r`nfrpc.exe -c frpc.toml`r`n"
[IO.File]::WriteAllText((Join-Path $Root "START_SAGI_FRPC.cmd"),$cmd,[Text.ASCIIEncoding]::new())

Write-Host "[6/6] 启动 frpc..."
Get-Process frpc -ErrorAction SilentlyContinue | Stop-Process -Force
Start-Process -FilePath (Join-Path $Root "frpc.exe") -ArgumentList "-c",$configPath -WorkingDirectory $Root
Start-Sleep -Seconds 3

try {
  Invoke-WebRequest -UseBasicParsing -Uri "http://127.0.0.1:7400/api/status" -TimeoutSec 3 | Out-Null
  Write-Host "frpc 本机状态接口正常"
} catch {
  Write-Warning "frpc 已启动，但状态接口暂未响应，请检查 E:\SAGI\frp\frpc.toml"
}

Write-Host ""
Write-Host ("完成。固定入口将是：https://" + $Domain)
Write-Host "不要关闭 GPT-SoVITS 和 SAGI GPT Bridge。"
