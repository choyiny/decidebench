#!/usr/bin/env bash
# pplx-decider-flash-v1.3: tools/pplx/serve.py (Perplexity's pplx_decider package, fast path) on :8793.
set -euo pipefail
pip install -q -r /work/pplx-flash13-model/requirements-fast.txt
exec python3 /work/repo/tools/pplx/serve.py --model /work/pplx-flash13-model --name pplx-decider-flash-v1.3 --port 8793
