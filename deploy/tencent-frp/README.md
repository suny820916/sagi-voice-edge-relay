# SAGI VOICE · 腾讯云固定通道

固定链路：

手机 SAGI VOICE → `https://voice.sagisports.cn` → 腾讯云 Caddy → frps → Windows frpc → SAGI GPT Bridge → GPT-SoVITS (`127.0.0.1:9880`)

## 现有环境（不改）

- 腾讯云香港 Ubuntu 24.04 / Docker
- Docker network: `sagi-net`
- Caddy 容器: `sagi-kit-web`
- Caddy 配置: `/opt/sagi-kit/Caddyfile`
- n8n 容器: `sagi-n8n`，内部端口 5678
- n8n 不参与音频链路
- GPT-SoVITS 9880 不直接暴露公网

## 服务端

`install-server.sh` 会创建 `/opt/sagi-frp`，使用官方 `ghcr.io/fatedier/frps:v0.72.0`，生成随机 token，并把 `voice.sagisports.cn` 安全追加到现有 Caddyfile。Caddy 先 validate，再热 reload，不重启 n8n。

腾讯云控制台还需要两个一次性动作：

1. DNS A 记录：`voice.sagisports.cn` → 当前腾讯云公网 IP。
2. 轻量应用服务器防火墙：允许 TCP 7000 入站。

80/443 继续由现有 Caddy 使用，不需要增加新的 Web 端口。

## Windows

`install-client.ps1` 会自动寻找当前 SAGI GPT Bridge 监听端口，明确排除 GPT-SoVITS 9880，下载并校验官方 frp v0.72.0 Windows amd64，然后生成 `E:\SAGI\frp\frpc.toml` 并启动 frpc。

FRP token 只保存在服务器 `/opt/sagi-frp/frp_token` 和电脑 `E:\SAGI\frp\frp_token.txt`，不提交 Git。

## 安全

- frpc ↔ frps 强制 TLS。
- frp 使用 token 文件鉴权。
- 9880 始终保持 localhost。
- 公网 HTTPS 由现有 Caddy 终止。
- n8n 不修改、不转发音频。
