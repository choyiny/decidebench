#!/usr/bin/env bash
# Tetractys v4 (nbKPS/Tetractys-v4-Loomed-FITQ2-GGUF@34579f6a, OpenMDW-1.1, zero PyTorch):
# pure C++20 annul_dory2_serve (Kith-Precision-Services/annul@3fff70a7, Apache-2.0) with Catalyst-CUDA on :8190.
set -euo pipefail

export PATH="/usr/local/cuda/bin:${PATH}"

if ! command -v cmake >/dev/null || ! command -v g++ >/dev/null; then
  apt-get update -qq && apt-get install -y -qq cmake g++ >/dev/null
fi

BUILD_DIR=/work/annul-build
CUBIN="${BUILD_DIR}/dory2_cuda.cubin"
mkdir -p "${BUILD_DIR}"

if [ ! -x "${BUILD_DIR}/annul_dory2_serve" ]; then
  cmake -S /work/annul -B "${BUILD_DIR}" \
    -DCMAKE_BUILD_TYPE=Release \
    -DANNUL_BACKEND_CATALYST_CUDA=ON \
    -DANNUL_BUILD_TESTS=OFF
  cmake --build "${BUILD_DIR}" --target annul_dory2_serve -j
fi

if [ ! -f "${CUBIN}" ]; then
  if command -v nvcc >/dev/null; then
    nvcc -O3 -std=c++20 --expt-relaxed-constexpr -arch=native --cubin \
      -I /work/annul/keel/include -I /work/annul/keel/src \
      /work/annul/keel/src/catalyst_dory2_kernels.cu -o "${CUBIN}" \
      || nvcc -O3 -std=c++20 --expt-relaxed-constexpr -arch=sm_80 --cubin \
        -I /work/annul/keel/include -I /work/annul/keel/src \
        /work/annul/keel/src/catalyst_dory2_kernels.cu -o "${CUBIN}"
  else
    echo "nvcc not found in container; install cuda-nvcc or pass a CUDA devel image" >&2
    exit 1
  fi
fi

exec "${BUILD_DIR}/annul_dory2_serve" \
  --device cuda \
  --cubin "${CUBIN}" \
  --gguf /work/tetractys-v4-model/Tetractys-v4-Loomed-FITQ2-6.00bpw.gguf \
  --tokenizer /work/tetractys-v4-model/tokenizer.json \
  --loops 4 \
  --slots 8 \
  --ctx 131072 \
  --max-request-tokens 32768 \
  --elastic-kv \
  --kv-quant tq8 \
  --kv-pool-tokens 65536 \
  --shared-prefix-cache \
  --max-vram-mib 12000 \
  --serve \
  --host 127.0.0.1 \
  --port 8190
