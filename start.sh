#!/bin/bash
# Starts Ollama and the gateway, then pulls and preloads the models.
set -uo pipefail
log() { echo "[start] $*"; }

if [[ ! "${API_KEY:-}" =~ ^[A-Za-z0-9_-]{32,}$ ]]; then
  log "FATAL: set API_KEY to 32+ characters (letters, digits, _ or -)."
  log "Generate one with: openssl rand -hex 32"
  sleep 10   # avoid a tight restart loop
  exit 1
fi

STATE=/tmp/ollama-state
mkdir -p "$STATE" "$OLLAMA_MODELS"
rm -f "$STATE/ready"

if command -v nvidia-smi >/dev/null && nvidia-smi -L; then
  log "GPU detected"
else
  log "WARNING: no GPU visible. Ollama will run on CPU and be very slow."
fi

env -u API_KEY ollama serve &
caddy run --config /etc/caddy/Caddyfile --adapter caddyfile &

prepare_models() {
  until ollama list >/dev/null 2>&1; do sleep 1; done
  local list first="" m n ok
  IFS=', ' read -ra list <<< "${MODELS:-}"
  for m in "${list[@]}"; do
    [[ -z "$m" ]] && continue
    ok=0
    for n in 1 2 3; do
      log "pulling $m (attempt $n)"
      if ollama pull "$m" 2>&1 | tail -n 1; then ok=1; break; fi
      sleep 5
    done
    if (( ! ok )); then
      log "ERROR: could not pull $m. /health stays at 503."
      return 1
    fi
    [[ -z "$first" ]] && first="$m"
  done
  if [[ -n "$first" ]]; then
    log "loading $first into GPU memory"
    ollama run "$first" "" >/dev/null 2>&1 || log "WARNING: could not preload $first"
    ollama ps
  fi
  touch "$STATE/ready"
  log "READY"
}
prepare_models &
PREP=$!

# If Ollama or Caddy dies, exit so RunPod restarts the container.
trap 'kill $(jobs -p) 2>/dev/null; exit 0' TERM INT
while [[ $(jobs -rp | grep -vcx "$PREP") -eq 2 ]]; do sleep 2; done
log "FATAL: Ollama or Caddy stopped"
kill $(jobs -p) 2>/dev/null
exit 1
