#!/usr/bin/env bash
# Nemotron 3.5 Decision 8B (NVFP4, Blackwell only): NVIDIA's vLLM image serves /v1/systemone on :8810.
set -euo pipefail
exec vllm serve /work/nemotron-model --served-model-name nemotron-3.5-decision-8b --host 127.0.0.1 --port 8810 \
  --max-model-len 32768 --max-num-batched-tokens 32768 --gpu-memory-utilization ${GPU_MEM_UTIL:-0.85}
