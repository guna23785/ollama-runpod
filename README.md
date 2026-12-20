# Ollama on RunPod: GPU, public HTTPS URL, API key

Internet -> RunPod HTTPS proxy -> Caddy :8000 (checks key) -> Ollama 127.0.0.1:11434 -> GPU

## 1. Build
### Option A: GitHub Actions (no local Docker)
Push this folder's contents to the root of a GitHub repository, branch `main`:

    git init -b main && git add . && git commit -m "Ollama RunPod image"
    git remote add origin https://github.com/YOURUSER/ollama-runpod.git
    git push -u origin main

The Actions run builds the image and its summary shows the exact name, such as
`ghcr.io/youruser/ollama-runpod:1.0.1`. Use that as the container image below.
Then make the package public (package page > Package settings > Change
visibility), or add registry credentials in RunPod.

### Option B: Local Docker
    docker login
    docker buildx build --platform linux/amd64 -t YOURUSER/ollama-runpod:1.0 --push .

Nothing secret is in the image, so it can be public.

## 2. Create the key
    openssl rand -hex 32

RunPod console > Secrets > Create Secret. Name: ollama_api_key. Value: the key.

## 3. Create the template (RunPod console > Templates > New Template)
| Field | Value |
|---|---|
| Container image | the image name from step 1 |
| Start command | leave empty |
| Container disk | 20 GB |
| Volume disk | 50 GB (more for large models) |
| Volume mount path | /workspace |
| HTTP port | 8000 (do not add 11434) |
| TCP ports | none |
| Env API_KEY | {{ RUNPOD_SECRET_ollama_api_key }} |
| Env MODELS | qwen2.5:7b (comma-separated for several; the first is preloaded) |

## 4. Deploy
Pods > Deploy > pick an NVIDIA GPU > select the template > Deploy On-Demand.
Wait for `[start] READY` in the logs. It should be preceded by `GPU detected`,
and the PROCESSOR column should say `100% GPU`.

## 5. Use it
    export URL=https://POD_ID-8000.proxy.runpod.net
    export KEY=your-key

    curl $URL/health                                  # ready
    curl -i $URL/api/tags                             # 401, no key
    curl -H "Authorization: Bearer $KEY" $URL/api/tags
    curl -N -H "Authorization: Bearer $KEY" $URL/api/chat \
      -d '{"model":"qwen2.5:7b","messages":[{"role":"user","content":"Hello"}]}'

OpenAI-compatible clients: base URL `$URL/v1`, API key = your key.

## Notes
- Keep streaming on. RunPod's proxy drops a connection after 100 seconds (error 524).
- Pull, delete, create, push and copy are blocked from the internet. To add a
  model, change MODELS, or run `ollama pull NAME` in the Pod's web terminal.
- Models live on /workspace, so they survive a stop/start.
- There is one shared key, no rate limiting and no per-user audit log.
- To rotate the key, update the secret and restart the Pod.
