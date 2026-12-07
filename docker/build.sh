#!/bin/bash
# SPDX-License-Identifier: BSD-3-Clause
set -euo pipefail

# Build COLMAP Docker image from the repository root.
SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"

case "$(uname -m)" in
    aarch64|arm64)
        IMAGE_TAG="colmap:arm64"
        TARGET_PLATFORM="linux/arm64"
        CUDA_VERSION="13.0.3"
        CUDA_ARCHITECTURES="121-real"
        ;;
    x86_64|amd64)
        IMAGE_TAG="colmap:latest"
        TARGET_PLATFORM="linux/amd64"
        CUDA_VERSION="12.9.2"
        CUDA_ARCHITECTURES="all-major"
        ;;
    *)
        echo "Unsupported build host architecture: $(uname -m)" >&2
        exit 1
        ;;
esac

docker build "$REPO_ROOT" \
    -f "$REPO_ROOT/docker/Dockerfile" \
    --platform "$TARGET_PLATFORM" \
    --build-arg NVIDIA_CUDA_VERSION="$CUDA_VERSION" \
    --build-arg CUDA_ARCHITECTURES="$CUDA_ARCHITECTURES" \
    -t "$IMAGE_TAG"
