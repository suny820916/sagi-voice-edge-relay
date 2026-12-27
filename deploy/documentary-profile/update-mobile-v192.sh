#!/usr/bin/env bash
set -euo pipefail
ref="${1:-}"
[[ "$ref" =~ ^[0-9a-f]{40}$ ]] || { echo "Provide reviewed full 40-character commit SHA."; exit 1; }
dest=/opt/sagi-kit/site/voice
test -s "$dest/index.html" && test -s "$dest/sw.js" && test -s "$dest/free-provider-adapters.mjs"
grep -q 'V1.9' "$dest/index.html" || { echo "Not V1.9; stopped."; exit 1; }
for file in football-director.mjs director-audio.mjs free-engine-router.mjs pronunciation-lexicon.mjs production-audio.mjs; do test -s "$dest/$file"; done
files=(voice-qa.mjs free-provider-adapters.mjs index.html sw.js)
stage="$(mktemp -d "$dest/.doc-stage.XXXXXX")"
backup="/opt/sagi-kit/voice-qa-backups/$(date -u +%Y%m%dT%H%M%S)-$$"
cleanup(){ for file in "${files[@]}"; do rm -f "$stage/$file"; done; rmdir "$stage" 2>/dev/null || true; }
trap cleanup EXIT
base="https://raw.githubusercontent.com/suny820916/sagi-voice-edge-relay/$ref/free-mobile"
for file in "${files[@]}"; do
 curl --fail --silent --show-error --retry 2 --connect-timeout 10 "$base/$file" -o "$stage/$file"
 test -s "$stage/$file"
done
grep -q 'V1.9.2' "$stage/index.html"
grep -q 'sagi_documentary' "$stage/free-provider-adapters.mjs"
grep -q 'v192-documentary' "$stage/sw.js"
mkdir -p "$backup"
for file in "${files[@]}"; do if test -e "$dest/$file"; then cp -p "$dest/$file" "$backup/$file"; fi; done
rollback(){ for file in "${files[@]}"; do if test -e "$backup/$file"; then cp -p "$backup/$file" "$dest/$file"; else rm -f "$dest/$file"; fi; done; echo "Static files reverted."; }
trap 'rollback; exit 1' ERR
for file in "${files[@]}"; do chmod 0644 "$stage/$file"; mv "$stage/$file" "$dest/$file"; done
trap - ERR
echo "Static update staged. Backup: $backup. Verify original and new voice on iPhone before acceptance."
