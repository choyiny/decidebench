#!/usr/bin/env bash
# pplx-decider-v1.3: tools/pplx/serve.py (Perplexity's pplx_decider package, fast path) on :8792.
set -euo pipefail
pip install -q -r /work/pplx13-model/requirements-fast.txt
exec python3 /work/repo/tools/pplx/serve.py --model /work/pplx13-model --name pplx-decider-v1.3 --port 8792
