#!/usr/bin/env bash
# Clef 2: tools/clef2/serve.py (the model card's joint_schema_model loader, n-gram table on CPU) on :30002.
# Qwen4 MoE needs Transformers >= 5.26; run.sh uses the vllm-openai:qwen4 image only for its Blackwell-ready torch.
set -euo pipefail
pip install -q transformers==5.27.1 tiktoken
exec python3 /work/repo/tools/clef2/serve.py --model /work/clef2-model --name clef-2 --port 30002
