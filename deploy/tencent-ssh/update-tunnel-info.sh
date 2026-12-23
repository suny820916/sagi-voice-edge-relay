#!/usr/bin/env bash
set -euo pipefail

if [ "$(id -u)" -ne 0 ]; then echo "run with sudo bash"; exit 1; fi

VOICE_DIR="/opt/sagi-kit/site/voice"
NETWORK="sagi-net"
SSH_HOST="43.129.80.106"
SSH_USER="sagi-tunnel"
REMOTE_PORT="18080"
GATEWAY="$(docker network inspect -f '{{(index .IPAM.Config 0).Gateway}}' "$NETWORK")"
HOST_FP="$(ssh-keygen -lf /etc/ssh/ssh_host_ed25519_key.pub -E sha256 | awk '{print $2}')"
HOST_KEY="$(awk '{print $1" "$2}' /etc/ssh/ssh_host_ed25519_key.pub)"
mkdir -p "$VOICE_DIR"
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
    }, f)
PY
echo "tunnel-info updated"
cat "$VOICE_DIR/tunnel-info.json"
