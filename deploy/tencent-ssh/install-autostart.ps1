$ErrorActionPreference = "Stop"
$Root = "E:\SAGI\ssh-tunnel"
$TaskName = "SAGI VOICE V1.9 SSH Tunnel"
$Source = Split-Path -Parent $MyInvocation.MyCommand.Path

New-Item -ItemType Directory -Force -Path $Root | Out-Null

$files = @(
  "start-client.ps1",
  "autostart-client.ps1",
  "check-client.ps1",
  "stop-client.ps1"
)
foreach($file in $files){
  $src = Join-Path $Source $file
  $dst = Join-Path $Root $file
  if(Test-Path $src){
    if([System.IO.Path]::GetFullPath($src) -ne [System.IO.Path]::GetFullPath($dst)){
      Copy-Item -Force $src $dst
    }
  }
}

$Auto = Join-Path $Root "autostart-client.ps1"
if(-not (Test-Path $Auto)){ throw "autostart-client.ps1 not found." }

$PowerShell = "$env:SystemRoot\System32\WindowsPowerShell\v1.0\powershell.exe"
$Arguments = '-NoProfile -WindowStyle Hidden -ExecutionPolicy Bypass -File "' + $Auto + '"'
$Action = New-ScheduledTaskAction -Execute $PowerShell -Argument $Arguments
$Trigger = New-ScheduledTaskTrigger -AtLogOn -User $env:USERNAME
$Settings = New-ScheduledTaskSettingsSet -StartWhenAvailable -MultipleInstances IgnoreNew -RestartCount 3 -RestartInterval (New-TimeSpan -Minutes 1)
$Principal = New-ScheduledTaskPrincipal -UserId ($env:USERDOMAIN + "\" + $env:USERNAME) -LogonType Interactive -RunLevel Limited

Register-ScheduledTask -TaskName $TaskName -Action $Action -Trigger $Trigger -Settings $Settings -Principal $Principal -Force | Out-Null
Start-ScheduledTask -TaskName $TaskName

Write-Host "SAGI VOICE V1.9 SSH tunnel auto-start is enabled." -ForegroundColor Green
Write-Host "After Windows sign-in, it waits for Bridge 16468 and then starts the fixed Tencent OpenSSH tunnel."
Write-Host "This does not start GPT-SoVITS or SAGI GPT Bridge, and does not change n8n, Edge, frp, or Quick Tunnel."
