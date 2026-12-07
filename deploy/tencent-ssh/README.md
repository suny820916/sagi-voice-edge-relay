# SAGI VOICE · 腾讯云 SSH 固定通道

最终链路：

手机 → `https://voice.sagisports.cn` → 现有腾讯云 Caddy → Docker 内部网关上的 SSH 反向转发 → Windows SAGI GPT Bridge `127.0.0.1:16468` → GPT-SoVITS `127.0.0.1:9880`。

## 当前固定基线

- GPT-SoVITS：本机 RTX 4060。
- GPT-SoVITS API：`127.0.0.1:9880`。
- SAGI GPT Bridge：固定 `127.0.0.1:16468`。
- 腾讯云 SSH：`43.129.80.106:22`，用户 `sagi-tunnel`。
- 反向转发：Docker 网关 `172.18.0.1:18080 -> 127.0.0.1:16468`。
- 手机固定入口：`https://voice.sagisports.cn`。
- 本机固定目录：`E:\SAGI\ssh-tunnel\`。

## 安全设计

- 不安装、不恢复 frp / Quick Tunnel / cloudflared。
- 公网不新增端口，只使用现有 SSH 22 和 HTTPS 443。
- 新建 `sagi-tunnel` 专用账号，仅允许 remote TCP forwarding。
- `MaxSessions 0` 禁止 shell/login/subsystem 会话，但保留转发。
- `GatewayPorts clientspecified` 仅为该专用账号启用。
- `PermitListen` 严格限制到 `sagi-net` Docker 内部网关的 18080。
- 远程监听不绑定公网网卡。
- Windows 使用独立 Ed25519 密钥，禁用密码认证。
- Windows 每次启动通道都会通过 HTTPS 发布的 SSH host fingerprint 校验服务器身份。
- GPT-SoVITS 9880 永远不直接暴露。
- n8n 不参与音频链路，不修改。
- V1.8 Edge 稳定基线不修改。

## 已有环境继续使用

当前机器不要重新部署服务器。优先运行 `update-existing-client.ps1` 做增量更新；它只替换 Windows 客户端脚本，保留 SSH 密钥、`ssh_config`、`known_hosts` 和腾讯云现有配置。

现有环境继续使用：

- `E:\SAGI\ssh-tunnel\ssh_config`
- `E:\SAGI\ssh-tunnel\known_hosts`
- `E:\SAGI\ssh-tunnel\RUN_SAGI_SSH_TUNNEL.ps1`
- `E:\SAGI\ssh-tunnel\sagi_tunnel_ed25519`

手动启动固定通道：

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\start-client.ps1
```

完整自检：

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\check-client.ps1
```

## 一次性开启登录后自动恢复

运行一次：

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\install-autostart.ps1
```

它只安装 Windows 当前用户的计划任务 `SAGI VOICE V1.9 SSH Tunnel`。Windows 登录后，任务会静默等待 SAGI GPT Bridge 的 `16468` 端口；Bridge 一旦启动，就自动建立腾讯云 OpenSSH 固定反向隧道。SSH 自身断线后仍由 `RUN_SAGI_SSH_TUNNEL.ps1` 每 5 秒重连。

注意：电脑关机时，本机 RTX 4060、GPT-SoVITS、Bridge 都停止，因此 GPT 声音不可用；电脑重新开机后仍需让 GPT-SoVITS 和 Bridge 启动。自动任务负责在 Bridge 出现后恢复 SSH 固定通道，不会启动或修改 n8n、Edge、frp、Quick Tunnel。

日志：

`E:\SAGI\ssh-tunnel\logs\ssh-tunnel.log`

## 首次新机器安装（仅保留，不用于当前机器重部署）

1. Windows 运行 `prepare-client.ps1`，生成公钥并自动复制。
2. 腾讯云运行 `install-server.sh`，按提示粘贴公钥。
3. Windows 运行 `start-client.ps1`，建立固定隧道。
4. 手机打开 `https://voice.sagisports.cn`。
