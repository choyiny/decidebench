#!/usr/bin/env bash
# Zils Zeppelin v1 (zils-ai/zeppelin-v1@f343f44): 0.50 z3-weekly BF16 + 0.25 REAX-1.5-Pro part-k78 NVFP4
# + 0.25 part-soup NVFP4 on one NVIDIA RTX PRO 6000 Blackwell (96 GB), serving POST /v1/systemone on :8825.
set -euo pipefail
export TOKENIZERS_PARALLELISM=false
export PYTORCH_CUDA_ALLOC_CONF=expandable_segments:True

ZEP_REV=f343f44248ddb54c09ed7e0590db28a17852ffa4
KARPO_COMMIT=c52d3507a254d3ad8423726c6bc6568c99113e7d

apt-get update -qq && apt-get install -y -qq --no-install-recommends python3 python3-venv python3-dev gcc g++ git curl
if [ ! -x /work/zeppelin-v1-venv/bin/hf ]; then
  python3 -m venv /work/zeppelin-v1-venv
  /work/zeppelin-v1-venv/bin/pip install -q torch==2.14.0 torchvision==0.29.0 --index-url https://download.pytorch.org/whl/cu130
  /work/zeppelin-v1-venv/bin/pip install -q \
    transformers==5.17.0 accelerate==1.15.0 safetensors==0.8.0 \
    flash-linear-attention==0.5.2 kernels==0.16.1 huggingface-hub==1.31.0 \
    einops==0.8.2 pillow==12.3.0 numpy "pybase64>=1.4" "backports.zstd>=1.0"
  rm -rf /work/karpo-decision
  git clone -q https://github.com/machinepulse-ai/karpo-decision /work/karpo-decision
  git -C /work/karpo-decision checkout -q "$KARPO_COMMIT"
  /work/zeppelin-v1-venv/bin/pip install -q --no-deps /work/karpo-decision
fi

PY=/work/zeppelin-v1-venv/bin/python
HF=/work/zeppelin-v1-venv/bin/hf
"$HF" download zils-ai/zeppelin-v1 --revision "$ZEP_REV" --local-dir /work/zeppelin-v1-repo
"$HF" download decisionmodels/REAX-1.5-Pro --revision 7ac4211fed83409d9bd100e8de40b2253e8d1bb9 \
  --include "part-k78/*" --include "part-soup/*" --local-dir /work/zeppelin-v1-weights
"$HF" download zils-ai/z3-weekly --revision 1eec8d67cd503b99c397801c33f2f1d5e0cdeb61 \
  --local-dir /work/zeppelin-v1-weights/z3-weekly
exec "$PY" /work/zeppelin-v1-repo/serve_multimodal.py \
  --model-root /work/zeppelin-v1-weights \
  --reax-engine-root /work/zeppelin-v1-repo/engine \
  --host 127.0.0.1 \
  --port 8825
