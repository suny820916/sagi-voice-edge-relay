# SAGI VOICE · 腾讯云 SSH 固定通道

最终链路：

手机 → `https://voice.sagisports.cn` → 现有腾讯云 Caddy → Docker 内部网关上的 SSH 反向转发 → Windows SAGI GPT Bridge → GPT-SoVITS `127.0.0.1:9880`。

## 安全设计

- 不安装 frp / cloudflared / 第三方穿透程序。
- 公网不新增端口，只使用现有 SSH 22 和 HTTPS 443。
- 新建 `sagi-tunnel` 专用账号，仅允许 remote TCP forwarding。
- `MaxSessions 0` 禁止 shell/login/subsystem 会话，但保留转发。
- `GatewayPorts clientspecified` 仅为该专用账号启用。
- `PermitListen` 严格限制到 `sagi-net` Docker 内部网关的 18080。
- 远程监听不绑定公网网卡。
- Windows 使用独立 Ed25519 密钥，禁用密码认证。
- Windows 首次连接通过 HTTPS 发布的 SSH host fingerprint 校验服务器身份。
- GPT-SoVITS 9880 永远不直接暴露。
- n8n 不参与音频链路，不修改。

## 使用顺序

1. Windows 运行 `prepare-client.ps1`，生成公钥并自动复制。
2. 腾讯云运行 `install-server.sh`，按提示粘贴公钥。
3. Windows 运行 `start-client.ps1`，自动建立固定隧道。
4. 手机打开 `https://voice.sagisports.cn`。
