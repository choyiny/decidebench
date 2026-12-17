#!/usr/bin/env bash
# Tetractys Nano v3.0.1 (nbKPS/Tetractys-Nano@269feab, Apache-2.0, exact BF16, zero PyTorch):
# pure C++20 annul_nano_serve (Kith-Precision-Services/annul@3ae825a) with Catalyst-CUDA on :8820.
set -euo pipefail

export PATH="/usr/local/cuda/bin:${PATH}"

if ! command -v cmake >/dev/null || ! command -v g++ >/dev/null; then
  apt-get update -qq && apt-get install -y -qq cmake g++ >/dev/null
fi

BUILD_DIR=/work/annul-build
CUBIN="${BUILD_DIR}/catalyst_gemma4.cubin"
mkdir -p "${BUILD_DIR}"

if [ ! -x "${BUILD_DIR}/annul_nano_serve" ]; then
  cmake -S /work/annul -B "${BUILD_DIR}" \
    -DCMAKE_BUILD_TYPE=Release \
    -DANNUL_BACKEND_CATALYST_CUDA=ON \
    -DANNUL_BUILD_GEMMA4_SERVE=ON \
    -DANNUL_BUILD_TESTS=OFF
  cmake --build "${BUILD_DIR}" --target annul_nano_serve -j
fi

if [ ! -f "${CUBIN}" ]; then
  if command -v nvcc >/dev/null; then
    nvcc -O3 -arch=native -cubin /work/annul/keel/src/catalyst_gemma4_kernels.cu -o "${CUBIN}" \
      || nvcc -O3 -arch=sm_86 -cubin /work/annul/keel/src/catalyst_gemma4_kernels.cu -o "${CUBIN}"
  else
    echo "nvcc not found in container; install cuda-nvcc or pass a CUDA devel image" >&2
    exit 1
  fi
fi

exec "${BUILD_DIR}/annul_nano_serve" \
  --model /work/tetractys-nano-model \
  --device cuda \
  --cubin "${CUBIN}" \
  --host 127.0.0.1 \
  --port 8820 \
  --slots 4 \
  --ctx 8192 \
  --prefill-chunk 64
