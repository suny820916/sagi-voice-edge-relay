#!/usr/bin/env bash
# Deliberately separate, static-only migration; no change to SSH/Caddy/n8n.
set -euo pipefail
ref="${1:-}"
[[ "$ref" =~ ^[0-9a-f]{40}$ ]] || { echo "Provide reviewed full 40-character commit SHA."; exit 1; }
dest=/opt/sagi-kit/site/voice
test -s "$dest/index.html" && test -s "$dest/sw.js"
grep -q 'V1.9' "$dest/index.html" || { echo "Not V1.9; stopped."; exit 1; }
for file in football-director.mjs director-audio.mjs free-provider-adapters.mjs pronunciation-lexicon.mjs; do test -s "$dest/$file"; done
stage="$(mktemp -d "$dest/.qa-stage.XXXXXX")"
backup="/opt/sagi-kit/voice-qa-backups/$(date -u +%Y%m%dT%H%M%S)-$$"
cleanup(){ rm -f "$stage"/{index.html,sw.js,voice-qa.mjs}; rmdir "$stage" 2>/dev/null || true; }
trap cleanup EXIT
base="https://raw.githubusercontent.com/suny820916/sagi-voice-edge-relay/$ref/free-mobile"
for file in index.html sw.js voice-qa.mjs; do
 curl --fail --silent --show-error --retry 2 --connect-timeout 10 "$base/$file" -o "$stage/$file"
 test -s "$stage/$file"
done
grep -q 'V1.9.1' "$stage/index.html"
grep -q 'voice-qa.mjs' "$stage/sw.js"
grep -q 'export async function transcribeQA' "$stage/voice-qa.mjs"
mkdir -p "$backup"
cp -p "$dest/index.html" "$dest/sw.js" "$backup/"
if test -e "$dest/voice-qa.mjs"; then cp -p "$dest/voice-qa.mjs" "$backup/"; fi
rollback(){
 cp -p "$backup/index.html" "$backup/sw.js" "$dest/"
 if test -e "$backup/voice-qa.mjs"; then cp -p "$backup/voice-qa.mjs" "$dest/"; else rm -f "$dest/voice-qa.mjs"; fi
 echo "Static update reverted."
}
trap 'rollback; exit 1' ERR
for file in voice-qa.mjs index.html sw.js; do
 chmod 0644 "$stage/$file"; mv "$stage/$file" "$dest/$file"
done
trap - ERR
echo "Static files updated; backup: $backup"
echo "Open original mobile URL and verify manually; do not claim production acceptance until tested."
