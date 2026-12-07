#!/usr/bin/env bash
set -euo pipefail

if [ "$(id -u)" -ne 0 ]; then echo "请用 sudo bash 运行"; exit 1; fi

DOMAIN="voice.sagisports.cn"
SSH_HOST="43.129.80.106"
SSH_USER="sagi-tunnel"
REMOTE_PORT="18080"
NETWORK="sagi-net"
CADDYFILE="/opt/sagi-kit/Caddyfile"
CADDY_CONTAINER="sagi-kit-web"
SITE_HOST="/opt/sagi-kit/site"
MOBILE_REF="d40ebc731d71884e47db1cec07ac94e4f3139a06"
MOBILE_BASE="https://raw.githubusercontent.com/suny820916/sagi-voice-edge-relay/${MOBILE_REF}/free-mobile"
SSHD_SNIPPET="/etc/ssh/sshd_config.d/99-sagi-tunnel.conf"

echo "[1/9] 清理已停用的 frp（不碰 n8n）"
docker rm -f sagi-frps >/dev/null 2>&1 || true
docker image rm ghcr.io/fatedier/frps:v0.72.0 >/dev/null 2>&1 || true
rm -rf /opt/sagi-frp

echo "[2/9] 检查现有 Docker/Caddy"
docker network inspect "$NETWORK" >/dev/null
docker inspect "$CADDY_CONTAINER" >/dev/null
test -f "$CADDYFILE"
GATEWAY="$(docker network inspect -f '{{(index .IPAM.Config 0).Gateway}}' "$NETWORK")"
if [ -z "$GATEWAY" ]; then echo "无法读取 $NETWORK 网关"; exit 1; fi
echo "Docker 内部网关：$GATEWAY"

echo "[3/9] 创建专用 SSH 隧道用户"
if ! id "$SSH_USER" >/dev/null 2>&1; then
  useradd -m -s /bin/bash "$SSH_USER"
fi
install -d -m 700 -o "$SSH_USER" -g "$SSH_USER" "/home/$SSH_USER/.ssh"

echo
echo "请粘贴 Windows 生成的 SAGI SSH 公钥（以 ssh-ed25519 开头），然后回车："
read -r PUBLIC_KEY
case "$PUBLIC_KEY" in
  ssh-ed25519\ *) ;;
  *) echo "公钥格式不正确，停止。"; exit 1 ;;
esac
printf "%s\n" "$PUBLIC_KEY" > "/home/$SSH_USER/.ssh/authorized_keys"
chown "$SSH_USER:$SSH_USER" "/home/$SSH_USER/.ssh/authorized_keys"
chmod 600 "/home/$SSH_USER/.ssh/authorized_keys"

echo "[4/9] 限制 SSH 账号：只允许远程端口转发"
if ! grep -Eq '^[[:space:]]*Include[[:space:]]+/etc/ssh/sshd_config.d/\*\.conf' /etc/ssh/sshd_config; then
  echo "当前 sshd_config 未启用 /etc/ssh/sshd_config.d/*.conf，停止以避免改坏 SSH。"
  exit 1
fi
cat > "$SSHD_SNIPPET" <<EOF
Match User $SSH_USER
    AuthenticationMethods publickey
    PubkeyAuthentication yes
    PasswordAuthentication no
    KbdInteractiveAuthentication no
    AllowTcpForwarding remote
    GatewayPorts clientspecified
    PermitListen $GATEWAY:$REMOTE_PORT
    PermitTTY no
    X11Forwarding no
    AllowAgentForwarding no
    PermitTunnel no
    PermitUserRC no
    MaxSessions 0
    ClientAliveInterval 30
    ClientAliveCountMax 3
EOF
/usr/sbin/sshd -t
systemctl reload ssh

echo "[5/9] 部署 V1.9 手机页面"
VOICE_DIR="$SITE_HOST/voice"
mkdir -p "$VOICE_DIR"
for file in index.html football-director.mjs director-audio.mjs free-engine-router.mjs free-provider-adapters.mjs reference-style.mjs pronunciation-lexicon.mjs production-audio.mjs sw.js manifest.webmanifest icon.svg; do
  curl -fL --retry 3 --connect-timeout 10 "$MOBILE_BASE/$file" -o "$VOICE_DIR/$file"
done
test -s "$VOICE_DIR/index.html"
grep -q "voice.sagisports.cn" "$VOICE_DIR/index.html"

echo "[6/9] 写入 SSH 隧道公开信息（无密钥）"
HOST_FP="$(ssh-keygen -lf /etc/ssh/ssh_host_ed25519_key.pub -E sha256 | awk '{print $2}')"
HOST_KEY="$(awk '{print $1" "$2}' /etc/ssh/ssh_host_ed25519_key.pub)"
python3 - "$VOICE_DIR/tunnel-info.json" "$SSH_HOST" "$SSH_USER" "$GATEWAY" "$REMOTE_PORT" "$HOST_FP" "$HOST_KEY" <<'PY'
import json, sys
path, ssh_host, ssh_user, remote_bind, remote_port, host_fp, host_key = sys.argv[1:]
with open(path, "w", encoding="utf-8") as f:
    json.dump({
        "ssh_host": ssh_host,
        "ssh_port": 22,
        "ssh_user": ssh_user,
        "remote_bind": remote_bind,
        "remote_port": int(remote_port),
        "host_fingerprint": host_fp,
        "host_public_key": host_key
    }, f, ensure_ascii=False)
PY

echo "[7/9] 更新 voice.sagisports.cn 的 Caddy 路由"
SITE_DEST="$(docker inspect -f '{{range .Mounts}}{{if eq .Source "/opt/sagi-kit/site"}}{{.Destination}}{{end}}{{end}}' "$CADDY_CONTAINER")"
if [ -z "$SITE_DEST" ]; then echo "无法识别 Caddy 的 /opt/sagi-kit/site 挂载路径"; exit 1; fi
VOICE_DEST="${SITE_DEST%/}/voice"
cp "$CADDYFILE" "$CADDYFILE.bak.$(date +%Y%m%d-%H%M%S)"
python3 - "$CADDYFILE" "$DOMAIN" <<'PY'
import sys, pathlib
p=pathlib.Path(sys.argv[1]); domain=sys.argv[2]
lines=p.read_text().splitlines()
out=[]; i=0
while i < len(lines):
    if lines[i].strip()==domain+" {":
        depth=0
        while i < len(lines):
            depth += lines[i].count("{") - lines[i].count("}")
            i += 1
            if depth<=0: break
        while i < len(lines) and not lines[i].strip(): i+=1
        continue
    out.append(lines[i]); i+=1
p.write_text("\n".join(out).rstrip()+"\n")
PY
cat >> "$CADDYFILE" <<EOF

$DOMAIN {
    encode zstd gzip

    route {
        @bridgeFrame query sagiBridge=1
        reverse_proxy @bridgeFrame $GATEWAY:$REMOTE_PORT

        reverse_proxy /api/* $GATEWAY:$REMOTE_PORT

        root * $VOICE_DEST
        try_files {path} /index.html
        file_server
    }
}
EOF

echo "[8/9] 校验并热重载 Caddy（不重启 n8n）"
docker exec "$CADDY_CONTAINER" caddy validate --config /etc/caddy/Caddyfile
docker exec "$CADDY_CONTAINER" caddy reload --config /etc/caddy/Caddyfile

echo "[9/9] 完成"
echo "手机固定地址：https://$DOMAIN"
echo "SSH 使用现有 22 端口；无需新增腾讯云防火墙端口。"
echo "远程转发只监听 Docker 内部地址：$GATEWAY:$REMOTE_PORT"
echo "SSH Host Fingerprint：$HOST_FP"
echo "n8n 未修改。"
