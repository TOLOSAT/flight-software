#!/usr/bin/env bash
# Copyright (c) TOLOSAT 2026
# SPDX-License-Identifier: Apache-2.0
set -euo pipefail

CONTAINER_NAME="tapas-container"
IMAGE_NAME="tolosat-devtool"
RUN_ARGS=(-d -i -t)
ATTACH=false
KILL=false
UPDATE=false

usage() {
    cat <<'EOF'
Usage: ./run-docker.sh [--attach] [--kill] [--update]

Builds and runs the development image for the Docker server's native architecture.
  -h, --help  Show this help.
  -a, --attach  Attach to the container, creating it if needed.
  -k, --kill  Stop the running container.
  --update  Rebuild the image without using the build cache.
EOF
}

fail() {
    echo "ERROR: $*" >&2
    exit 1
}

require_docker() {
    command -v docker >/dev/null 2>&1 || fail "docker not found in PATH."
    docker info >/dev/null 2>&1 || fail "Docker daemon is not running or not accessible."
    docker buildx version >/dev/null 2>&1 || fail "Docker buildx is required."
}

docker_arch() {
    case "$(docker info --format '{{.Architecture}}')" in
        x86_64|amd64) echo amd64 ;;
        aarch64|arm64) echo arm64 ;;
        *) fail "Unsupported Docker server architecture." ;;
    esac
}

image_arch() {
    docker image inspect "${IMAGE_NAME}:latest" --format '{{.Architecture}}' 2>/dev/null || true
}

build_image() {
    local args=(buildx build --platform "${PLATFORM}" --tag "${IMAGE_NAME}:latest" --load)
    if [[ "${UPDATE}" == true ]]; then
        args+=(--no-cache)
    fi
    docker "${args[@]}" .
}

ensure_image() {
    local arch
    arch="$(image_arch)"
    if [[ "${arch}" != "${TARGET_ARCH}" ]]; then
        echo "Building ${IMAGE_NAME}:latest for ${PLATFORM}..."
        build_image
        arch="$(image_arch)"
        [[ "${arch}" == "${TARGET_ARCH}" ]] || fail "Built image architecture '${arch}', expected '${TARGET_ARCH}'."
    fi
}

while [[ $# -gt 0 ]]; do
    case "$1" in
        -h|--help)
            usage
            exit 0
            ;;
        -a|--attach)
            ATTACH=true
            shift
            ;;
        -k|--kill)
            KILL=true
            shift
            ;;
        --update)
            UPDATE=true
            shift
            ;;
        *)
            echo "Unknown option: $1" >&2
            usage >&2
            exit 2
            ;;
    esac
done

require_docker
TARGET_ARCH="$(docker_arch)"
PLATFORM="linux/${TARGET_ARCH}"

if [[ "${UPDATE}" == true ]]; then
    build_image
    [[ "$(image_arch)" == "${TARGET_ARCH}" ]] || fail "Updated image architecture does not match '${TARGET_ARCH}'."
    exit 0
fi

RUNNING_CONTAINER="$(docker ps -q -f "name=^${CONTAINER_NAME}$" || true)"
if [[ "${KILL}" == true ]]; then
    [[ -n "${RUNNING_CONTAINER}" ]] || fail "Container '${CONTAINER_NAME}' is not running."
    docker kill "${CONTAINER_NAME}" >/dev/null
    exit 0
fi

ensure_image

if [[ -n "${RUNNING_CONTAINER}" ]]; then
    if [[ "${ATTACH}" == true ]]; then
        docker attach "${CONTAINER_NAME}"
    else
        echo "Container '${CONTAINER_NAME}' is already running."
    fi
    exit 0
fi

if [[ "${ATTACH}" == true ]]; then
    RUN_ARGS=(-i -t)
fi

REPO_DIR="$(pwd -P)"
CONTAINER_WORKDIR="${TAPAS_CONTAINER_WORKDIR:-${REPO_DIR}}"

docker run "${RUN_ARGS[@]}" --rm \
    --platform "${PLATFORM}" \
    --name "${CONTAINER_NAME}" \
    --hostname "${CONTAINER_NAME}" \
    --net=host \
    --volume "${REPO_DIR}:${CONTAINER_WORKDIR}" \
    --workdir "${CONTAINER_WORKDIR}" \
    --env "TAPAS_WORKSPACE=${CONTAINER_WORKDIR}" \
    "${IMAGE_NAME}:latest"
