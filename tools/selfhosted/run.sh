#!/usr/bin/env bash
# Run self-hosted entries on a CUDA box over SSH (GPU_SSH in .env) and copy the results back.
#   tools/selfhosted/run.sh setup | <group>
set -euo pipefail
cd "$(dirname "$0")/../.."
GPU_SSH=${GPU_SSH:-$(grep '^GPU_SSH=' .env | cut -d= -f2-)}
[ -n "$GPU_SSH" ] || { echo "set GPU_SSH=<user>@<host> in .env" >&2; exit 1; }
IMAGE=$(grep '^GPU_IMAGE=' .env | cut -d= -f2- || true); IMAGE=${IMAGE:-vllm-node-tf5:latest}
MEM=$(grep '^GPU_MEM_UTIL=' .env | cut -d= -f2- || true)
group=${1:?usage: run.sh setup|<group>}
remote() { ssh -o BatchMode=yes -o ServerAliveInterval=30 -o ServerAliveCountMax=10 "$GPU_SSH" "$@"; }

remote "mkdir -p ~/decidebench-tmp/repo ~/decidebench-tmp/hf-cache"
rsync -a --delete --exclude .env --exclude .venv --exclude .superpowers --exclude build ./ "$GPU_SSH:decidebench-tmp/repo/"

docker_run() {
  remote "docker rm -f $1 >/dev/null 2>&1 || true; docker run -d --name $1 --gpus all --network host --ipc host \
    -v \$HOME/decidebench-tmp:/work -v \$HOME/decidebench-tmp/hf-cache:/root/.cache/huggingface \
    -e HF_HUB_DISABLE_PROGRESS_BARS=1 ${MEM:+-e GPU_MEM_UTIL=$MEM} --entrypoint bash $IMAGE $2 >/dev/null"
}

if [ "$group" = setup ]; then
  docker_run db-setup /work/repo/tools/selfhosted/groups/setup.sh
  remote "rc=\$(docker wait db-setup); docker logs --tail 20 db-setup; docker rm db-setup >/dev/null; exit \$rc"
  exit 0
fi

conc=4; ready=''; image=''
case $group in
  tev)     entries="tev tev.zero_shot";           health="http://127.0.0.1:8092/v1/models" ;;
  clm)     entries="clm";                         health="http://127.0.0.1:8700/health" ;;
  laya)    entries="laya-typed";                  health="http://127.0.0.1:8710/v1/models" ;;
  decider) entries="decider-2b";                  health="http://127.0.0.1:8720/health" ;;
  kev)     entries="kev-4b";                      health="http://127.0.0.1:8009/openapi.json" ;;
  decider4b) entries="decider-4b";                health="http://127.0.0.1:8721/health" ;;
  kev9b)   entries="kev-9b";                      health="http://127.0.0.1:8010/v1/models" ;;
  jevk5)   entries="jevk5";                       health="http://127.0.0.1:8730/health" ;;
  imajev)  entries="imajev-4b";                   health="http://127.0.0.1:8765/v1/models" ;;
  julia)   entries="julia-1";                     health="http://127.0.0.1:8740/v1/models" ;;
  jeff800m) entries="jeff-800m"; conc=1;          health="http://127.0.0.1:8750/health"; ready='"ready"' ;;
  jeff2b)  entries="jeff-2b"; conc=1;             health="http://127.0.0.1:8751/health"; ready='"ready"' ;;
  jeffgemma4) entries="jeff-gemma4"; conc=1;      health="http://127.0.0.1:8752/health"; ready='"ready"' ;;
  gliner)  entries="gliner-decide";               health="http://127.0.0.1:8760/v1/models" ;;
  nimble)  entries="nimble-9b";                  health="http://127.0.0.1:8770/v1/models" ;;
  yev)     entries="yev0-4b";                     health="http://127.0.0.1:8780/health" ;;
  yev1)    entries="yev1-4b"; image=vllm/vllm-openai:v0.31.0; health="http://127.0.0.1:8781/health" ;;
  yev2-35b) entries="yev2-35b-a3b"; image=vllm/vllm-openai:v0.31.0; health="http://127.0.0.1:8782/health" ;;
  yev2qwenfp8) entries="yev2-qwen36-35b-a3b-fp8"; image=vllm/vllm-openai:v0.31.0; health="http://127.0.0.1:8783/health" ;;
  yev2qwennvfp4) entries="yev2-qwen36-35b-a3b-nvfp4"; image=vllm/vllm-openai:v0.31.0; health="http://127.0.0.1:8784/health" ;;
  yev2fp8ckpt) entries="yev2-35b-a3b-fp8"; image=vllm/vllm-openai:v0.31.0; health="http://127.0.0.1:8785/health" ;;
  yev3-35b) entries="yev3-35b-a3b"; image=vllm/vllm-openai@sha256:63a160daa7b2c7eac713d2097c6d84d52d4ccf9a935788acdd610a563d39d286; health="http://127.0.0.1:8787/health" ;;
  yev0-35b) entries="yev0-35b-a3b"; image=vllm/vllm-openai:v0.31.0; health="http://127.0.0.1:8786/health" ;;
  clef)    entries="clef-27b"; image=lmsysorg/sglang:dev-clef; health="http://127.0.0.1:30000/v1/models" ;;
  clef2)   entries="clef-2"; image=vllm/vllm-openai@sha256:63a160daa7b2c7eac713d2097c6d84d52d4ccf9a935788acdd610a563d39d286; health="http://127.0.0.1:30002/v1/models" ;;
  nemotron) entries="nemotron-3-5-decision"; image=vllm/vllm-openai:nemotron-3.5-decision-8b; health="http://127.0.0.1:8810/v1/models" ;;
  clefflash) entries="clef-flash-9b"; image=lmsysorg/sglang:dev-clef; health="http://127.0.0.1:30001/v1/models" ;;
  pplx)    entries="pplx-decider"; image=vllm/vllm-openai:v0.31.0; health="http://127.0.0.1:8790/v1/models" ;;
  pplxflash) entries="pplx-decider-flash"; image=vllm/vllm-openai:v0.31.0; health="http://127.0.0.1:8791/v1/models" ;;
  pplx13)  entries="pplx-decider-v1-3"; image=vllm/vllm-openai:v0.31.0; health="http://127.0.0.1:8792/v1/models" ;;
  pplxflash13) entries="pplx-decider-flash-v1-3"; image=vllm/vllm-openai:v0.31.0; health="http://127.0.0.1:8793/v1/models" ;;
  openjevflash) entries="openjev-flash-9b"; image=vllm/vllm-openai:v0.29.0; health="http://127.0.0.1:8800/v1/version" ;;
  zeppelin-v1) entries="zeppelin-v1 zeppelin-v1.zero_shot"; conc=1; image=nvidia/cuda:13.0.2-runtime-ubuntu24.04; health="http://127.0.0.1:8825/healthz" ;;
  *) echo "unknown group $group" >&2; exit 1 ;;
esac
IMAGE=${image:-$IMAGE}

others() { remote "for p in \$(nvidia-smi --query-compute-apps=pid --format=csv,noheader); do ps -o user=,pid=,args= -p \$p; done" | grep -v '^root ' || true; }
busy=$(remote "for p in \$(nvidia-smi --query-compute-apps=pid --format=csv,noheader); do ps -o user=,pid=,args= -p \$p; done")
[ -z "$busy" ] || { echo "[$group] GPU is in use; not timing on a shared GPU:" >&2; echo "$busy" >&2; exit 1; }

trap 'remote "docker rm -f db-$group >/dev/null 2>&1 || true"' EXIT
docker_run "db-$group" "/work/repo/tools/selfhosted/groups/$group.sh"
echo "[$group] waiting for $health"
remote "for i in \$(seq 1 1440); do curl -sf $health | grep -q '$ready' && exit 0; \
  docker ps -q --filter name=db-$group | grep -q . || { docker logs --tail 40 db-$group; exit 1; }; sleep 5; done; \
  docker logs --tail 40 db-$group; exit 1"
commit="decidebench@$(git rev-parse --short HEAD)$(git diff --quiet HEAD -- decidebench tools || echo '-dirty')"
if [ "${DECIDEBENCH_SET:-v1}" = v2 ]; then
  remote "cd ~/decidebench-tmp/repo && DECIDEBENCH_HARNESS_COMMIT=$commit bash -lc 'uv run python tools/v2/run_v2.py --entry $entries --fresh --concurrency $conc'"
else
  remote "cd ~/decidebench-tmp/repo && DECIDEBENCH_HARNESS_COMMIT=$commit bash -lc 'uv run python -m decidebench.run --entry $entries --fresh --status verified --concurrency $conc'"
fi
shared=$(others)
[ -z "$shared" ] || { echo "[$group] another process used the GPU during the run; timing is not clean:" >&2; echo "$shared" >&2; exit 1; }
if [ "${DECIDEBENCH_SET:-v1}" = v2 ]; then
  rsync -a "$GPU_SSH:decidebench-tmp/repo/results/v2/" results/v2/
  echo "[$group] done: $entries"; exit 0
fi
for e in $entries; do
  case $e in
    *.*) rsync -a "$GPU_SSH:decidebench-tmp/repo/results/v1/variants/$e.jsonl" results/v1/variants/ ;;
    *)   rsync -a "$GPU_SSH:decidebench-tmp/repo/results/v1/$e.jsonl" results/v1/
         rsync -a "$GPU_SSH:decidebench-tmp/repo/results/v1/meta/$e.json" results/v1/meta/ ;;
  esac
done
echo "[$group] done: $entries"
