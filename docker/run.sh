#!/bin/bash
# SPDX-License-Identifier: BSD-3-Clause
set -euo pipefail

# Check if any argument is provided.
if [ $# -eq 0 ]; then
    echo "Usage: $0 <host_directory>"
    echo "Example: $0 ../dataset/"
    exit 1
fi

HOST_DIR=$(realpath "$1")
if [ ! -d "$HOST_DIR" ]; then
    echo "Error: Directory '$HOST_DIR' does not exist." >&2
    exit 1
fi

DOCKER_REPOSITORY="${COLMAP_DOCKER_REPOSITORY:-colmap/colmap}"

case "$(uname -m)" in
    aarch64|arm64)
        LOCAL_IMAGE="colmap:arm64"
        REGISTRY_IMAGE="${DOCKER_REPOSITORY}:arm64"
        ;;
    x86_64|amd64)
        LOCAL_IMAGE="colmap:latest"
        REGISTRY_IMAGE="${DOCKER_REPOSITORY}:latest"
        ;;
    *)
        echo "Unsupported host architecture: $(uname -m)" >&2
        exit 1
        ;;
esac

if ! docker info >/dev/null 2>&1; then
    echo "Cannot access the Docker daemon. You need administrator privileges to configure Docker access." >&2
    exit 1
fi

if docker image inspect "$LOCAL_IMAGE" >/dev/null 2>&1; then
    echo "Using local COLMAP Docker image..."
    COLMAP_IMAGE="$LOCAL_IMAGE"
else
    echo "Local COLMAP image not found, pulling official image..."
    docker pull "$REGISTRY_IMAGE"
    COLMAP_IMAGE="$REGISTRY_IMAGE"
fi

echo "Running COLMAP container with directory: $HOST_DIR"

USER_ARGS=(
    --user "$(id -u):$(id -g)"
    -e HOME=/tmp
)
read -r -a HOST_GROUP_IDS <<< "$(id -G)"
for group_id in "${HOST_GROUP_IDS[@]}"; do
    USER_ARGS+=( --group-add "$group_id" )
done

# GPU access is the default; CPU-only execution must be selected explicitly.
if [[ "${COLMAP_DOCKER_CPU_ONLY:-0}" == "1" ]]; then
    echo "Starting in explicit CPU-only mode."
else
    echo "Testing NVIDIA GPU access..."
    if ! docker run --rm --gpus all "${USER_ARGS[@]}" "${COLMAP_IMAGE}" nvidia-smi; then
        echo "GPU access failed. Check the NVIDIA Container Toolkit or set COLMAP_DOCKER_CPU_ONLY=1 for CPU-only use." >&2
        exit 1
    fi
fi

# --- Build Docker Arguments ---
DOCKER_ARGS=(
    -it --rm
    "${USER_ARGS[@]}"
    -v "${HOST_DIR}:/working"
    -w /working
)
if [[ "${COLMAP_DOCKER_CPU_ONLY:-0}" != "1" ]]; then
    DOCKER_ARGS+=( --gpus all )
fi

# --- Execute the Container ---
# Always start an interactive bash shell.
echo "Starting interactive bash shell..."
docker run "${DOCKER_ARGS[@]}" "${COLMAP_IMAGE}" bash