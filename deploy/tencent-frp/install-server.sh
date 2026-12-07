#!/usr/bin/env bash
set -euo pipefail

ROOT="/opt/sagi-frp"
CADDYFILE="/opt/sagi-kit/Caddyfile"
CADDY_CONTAINER="sagi-kit-web"
NETWORK="sagi-net"
DOMAIN="voice.sagisports.cn"

echo "[1/7] 检查现有 SAGI / n8n 环境"
docker network inspect "$NETWORK" >/dev/null
docker inspect "$CADDY_CONTAINER" >/dev/null
test -f "$CADDYFILE"

mkdir -p "$ROOT"
cd "$ROOT"

echo "[2/7] 写入 frps 配置"
cat > frps.toml <<'EOF'
bindPort = 7000
vhostHTTPPort = 8080

auth.method = "token"
auth.tokenSource.type = "file"
auth.tokenSource.file.path = "/etc/frp/token"

transport.tls.force = true
transport.maxPoolCount = 5

log.to = "console"
log.level = "info"
log.maxDays = 3
EOF

if [ ! -s frp_token ]; then
  umask 077
  openssl rand -hex 32 > frp_token
fi
chmod 600 frp_token

cat > docker-compose.yml <<'EOF'
services:
  sagi-frps:
    image: ghcr.io/fatedier/frps:v0.72.0
    container_name: sagi-frps
    restart: unless-stopped
    command: ["-c", "/etc/frp/frps.toml"]
    volumes:
      - ./frps.toml:/etc/frp/frps.toml:ro
      - ./frp_token:/etc/frp/token:ro
    ports:
      - "7000:7000"
    networks:
      - sagi-net

networks:
  sagi-net:
    external: true
EOF

echo "[3/7] 启动 frps"
docker compose -f docker-compose.yml pull
docker compose -f docker-compose.yml up -d

echo "[4/7] 检查 frps"
sleep 2
docker exec sagi-frps frps verify -c /etc/frp/frps.toml
docker ps --filter name=sagi-frps --format "{{.Names}} {{.Status}} {{.Ports}}"

echo "[5/7] 安全追加 Caddy 站点"
if ! grep -q "^${DOMAIN} {" "$CADDYFILE"; then
  cp "$CADDYFILE" "$CADDYFILE.bak.$(date +%Y%m%d-%H%M%S)"
  cat >> "$CADDYFILE" <<'EOF'

voice.sagisports.cn {
    encode zstd gzip
    reverse_proxy sagi-frps:8080
}
EOF
fi

echo "[6/7] 验证并热重载 Caddy（不重启 n8n）"
docker exec "$CADDY_CONTAINER" caddy validate --config /etc/caddy/Caddyfile
docker exec "$CADDY_CONTAINER" caddy reload --config /etc/caddy/Caddyfile

echo "[7/7] 完成"
echo
echo "请在腾讯云 DNS 增加：voice.sagisports.cn -> 当前服务器公网 IP"
echo "请在腾讯云轻量应用服务器防火墙增加 TCP 7000 入站规则。"
echo
echo "FRP_TOKEN（只复制到你的 Windows 电脑，不要发到聊天/截图）："
cat "$ROOT/frp_token"
echo
echo "n8n 未修改。现有 Caddy 80/443 未更换。"
