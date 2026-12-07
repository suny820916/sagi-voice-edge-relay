$ErrorActionPreference = "Stop"
$Root = "E:\SAGI\ssh-tunnel"
$Key = Join-Path $Root "sagi_tunnel_ed25519"
New-Item -ItemType Directory -Force -Path $Root | Out-Null

if(-not (Get-Command ssh.exe -ErrorAction SilentlyContinue) -or -not (Get-Command ssh-keygen.exe -ErrorAction SilentlyContinue)){
  throw "Windows OpenSSH Client 未安装。请到 设置 > 系统 > 可选功能 安装 OpenSSH Client。"
}

if(-not (Test-Path $Key)){
  & ssh-keygen.exe -t ed25519 -f $Key -N "" -C "sagi-voice-tunnel"
  if($LASTEXITCODE -ne 0){ throw "SSH 密钥生成失败" }
}

$pub = (Get-Content ($Key + ".pub") -Raw).Trim()
Set-Clipboard -Value $pub
Write-Host ""
Write-Host "SAGI SSH 公钥已经生成并复制到剪贴板。" -ForegroundColor Green
Write-Host "下一步：回腾讯云终端运行服务器安装脚本，在提示时直接 Ctrl+V 粘贴此公钥。" -ForegroundColor Yellow
Write-Host ""
Write-Host $pub
