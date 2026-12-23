#!/usr/bin/env bash
set -euo pipefail

ROOT="/opt/sagi-frp"
CADDYFILE="/opt/sagi-kit/Caddyfile"
CADDY_CONTAINER="sagi-kit-web"
NETWORK="sagi-net"
DOMAIN="voice.sagisports.cn"
SITE_HOST="/opt/sagi-kit/site"
MOBILE_REF="f0e6bb584b2c4907fb1e35ab1e7f7e9a4d57cfb5"
MOBILE_BASE="https://raw.githubusercontent.com/suny820916/sagi-voice-edge-relay/${MOBILE_REF}/free-mobile"

echo "[1/7] 检查现有 SAGI / n8n 环境"
docker network inspect "$NETWORK" >/dev/null
docker inspect "$CADDY_CONTAINER" >/dev/null
test -f "$CADDYFILE"

mkdir -p "$ROOT"
mkdir -p "$SITE_HOST/voice"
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

echo "[5/8] 部署 V1.9 手机静态页面到腾讯云"
VOICE_DIR="$SITE_HOST/voice"
for file in index.html football-director.mjs director-audio.mjs free-engine-router.mjs free-provider-adapters.mjs reference-style.mjs pronunciation-lexicon.mjs production-audio.mjs sw.js manifest.webmanifest icon.svg; do
  curl -fL --retry 3 --connect-timeout 10 "$MOBILE_BASE/$file" -o "$VOICE_DIR/$file"
done
test -s "$VOICE_DIR/index.html"
grep -q "voice.sagisports.cn" "$VOICE_DIR/index.html"

SITE_DEST="$(docker inspect -f '{{range .Mounts}}{{if eq .Source "/opt/sagi-kit/site"}}{{.Destination}}{{end}}{{end}}' "$CADDY_CONTAINER")"
if [ -z "$SITE_DEST" ]; then
  echo "未自动识别 /opt/sagi-kit/site 的容器挂载路径，停止以保护现有 Caddy。"
  exit 1
fi
VOICE_DEST="${SITE_DEST%/}/voice"

echo "[6/8] 安全追加 Caddy 站点"
if ! grep -q "^${DOMAIN} {" "$CADDYFILE"; then
  cp "$CADDYFILE" "$CADDYFILE.bak.$(date +%Y%m%d-%H%M%S)"
  cat >> "$CADDYFILE" <<EOF

voice.sagisports.cn {
    encode zstd gzip

    route {
        @bridgeFrame query sagiBridge=1
        reverse_proxy @bridgeFrame sagi-frps:8080

        reverse_proxy /api/* sagi-frps:8080

        root * $VOICE_DEST
        try_files {path} /index.html
        file_server
    }
}
EOF
fi

echo "[7/8] 验证并热重载 Caddy（不重启 n8n）"
docker exec "$CADDY_CONTAINER" caddy validate --config /etc/caddy/Caddyfile
docker exec "$CADDY_CONTAINER" caddy reload --config /etc/caddy/Caddyfile

echo "[8/8] 完成"
echo
echo "请在腾讯云 DNS 增加：voice.sagisports.cn -> 当前服务器公网 IP"
echo "请在腾讯云轻量应用服务器防火墙增加 TCP 7000 入站规则。"
echo
echo "FRP_TOKEN（只复制到你的 Windows 电脑，不要发到聊天/截图）："
cat "$ROOT/frp_token"
echo
echo "n8n 未修改。现有 Caddy 80/443 未更换。"
