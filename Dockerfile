# Ollama (NVIDIA GPU) + Caddy API-key gateway, for RunPod Pods.
# Only COPY steps: cross-building on an Apple Silicon Mac needs no emulation.
FROM caddy:2 AS caddy

FROM ollama/ollama:0.40.25
COPY --from=caddy /usr/bin/caddy /usr/local/bin/caddy
COPY Caddyfile /etc/caddy/Caddyfile
COPY --chmod=755 start.sh /start.sh

# Ollama listens on loopback only. Caddy on :8000 is the sole public entry.
ENV OLLAMA_HOST=127.0.0.1:11434 \
    OLLAMA_MODELS=/workspace/ollama/models \
    OLLAMA_KEEP_ALIVE=-1 \
    OLLAMA_NO_CLOUD=1 \
    MODELS=qwen2.5:7b

EXPOSE 8000
ENTRYPOINT ["/start.sh"]
