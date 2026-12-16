#!/usr/bin/env bash
# : tools/pplx/serve.py (Perplexity's pplx_decider package, fast path) on :.
set -euo pipefail
pip install -q -r /work//requirements-fast.txt
exec python3 /work/repo/tools/pplx/serve.py --model /work/ --name  --port 
