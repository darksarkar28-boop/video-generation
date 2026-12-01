#!/usr/bin/env bash
set -euo pipefail

here=$(cd "$(dirname "$0")" && pwd)
out=${1:-tiger-vs-lion.mp4}
runner=${H3_HOME:-/workspace/scratch/minimax-h3}/sd-cli
models=${H3_MODEL_DIR:-${H3_HOME:-/workspace/scratch/minimax-h3}/models}
threads=${H3_THREADS:-4}

if [[ -e "$out" ]]; then
    echo "Output already exists: $out. Choose a new filename." >&2
    exit 1
fi
work=$(mktemp -d)
trap 'rm -rf -- "$work"' EXIT
"$runner" -M vid_gen --backend cpu --mmap -t "$threads" \
    --diffusion-model "$models/minimax_h3_fl2va_hyperflow_flash_14b-Q4_K_M.gguf" \
    --llm "$models/Qwen3VL-4B-Instruct-Q4_K_M.gguf" \
    --embeddings-connectors "$models/mmh3-4b-ClipProj-v3.1.safetensors" \
    --vae "$models/minimax_h3_sol_vae_fp16.safetensors" \
    --audio-vae "$models/minimax_h3_audio_vae_fp32.safetensors" \
    --temporal-tiling --sampling-method euler --cfg-scale 1 --sigmas hyperflow-h3-flash-6 \
    -W 384 -H 224 --fps 24 --video-frames 124 --rng cpu -s 42 \
    -p "$(cat "$here/prompt.txt")" -o "$work/render.avi"
"$here/finish.sh" "$work/render.avi" "$out"
