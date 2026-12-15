#!/usr/bin/env bash
# yev3-35b-a3b: yev2-35b.sh on the Qwen4-35B-A3B FP8 base (adapter merged into its bf16 layers); :8107 and :8787.
# Qwen4 needs vLLM >= 0.36 (unreleased): run.sh pins the vllm-openai:qwen4 nightly image by digest. The first start
# JIT-compiles FlashInfer kernels and can pass vLLM's 600 s ready timeout, hence VLLM_ENGINE_READY_TIMEOUT_S.
# Qwen4's tokenizer is remote code, so it loads through yev's load_tokenizer (trust_remote_code from its auto_map).
set -euo pipefail
pip install -q --no-deps -e /work/yev3
pip install -q tiktoken xgrammar
VLLM_ENGINE_READY_TIMEOUT_S=3600 vllm serve /work/yev3-35b-a3b-model --host 127.0.0.1 --port 8107 --served-model-name yev --dtype bfloat16 \
  --max-model-len 16385 --enable-prefix-caching --generation-config vllm --logprobs-mode processed_logprobs \
  --max-logprobs 26 --max-num-seqs 64 --gpu-memory-utilization ${GPU_MEM_UTIL:-0.85} --trust-remote-code &
for _ in $(seq 720); do curl -fsS --max-time 5 http://127.0.0.1:8107/health >/dev/null 2>&1 && break; sleep 5; done
curl -fsS --max-time 5 http://127.0.0.1:8107/health >/dev/null || { echo "vLLM did not come up" >&2; exit 1; }
exec python3 -c '
import uvicorn
from yev.train.tokenizer import load_tokenizer
from yev.serve.app import create_app
from yev.serve.backends import make_backend
from yev.serve.remote import RemoteEngine
engine = RemoteEngine(load_tokenizer("/work/yev3-35b-a3b-model"), make_backend("vllm", "http://127.0.0.1:8107"),
                      "/work/yev3-35b-a3b-model/calibration.json", max_len=16384)
uvicorn.run(create_app(engine, model_name="yev3-35b-a3b"), host="127.0.0.1", port=8787)'
