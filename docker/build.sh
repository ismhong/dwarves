#!/bin/bash
# SPDX-License-Identifier: GPL-2.0-only
set -e

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(dirname "$SCRIPT_DIR")"
OUTPUT_DIR="${OUTPUT_DIR:-$PROJECT_ROOT/dist}"

usage() {
    cat <<EOF
Build statically linked pahole binaries for multiple architectures.

Usage: $0 [OPTIONS] [TARGETS...]

TARGETS:
  all         Build for all platforms (default)
  amd64       Build for linux/amd64 only
  arm64       Build for linux/arm64 only

OPTIONS:
  -o, --output DIR    Output directory (default: ./dist)
  -h, --help          Show this help

EXAMPLES:
  $0                  # Build for all platforms
  $0 amd64            # Build for x86_64 only
  $0 arm64            # Build for arm64 only
  $0 -o ./out all     # Build all to ./out directory
EOF
    exit 0
}

check_buildx() {
    if ! docker buildx version &>/dev/null; then
        echo "Error: docker buildx is required" >&2
        exit 1
    fi
}

setup_builder() {
    local builder_name="pahole-builder"
    if ! docker buildx inspect "$builder_name" &>/dev/null; then
        echo "Creating buildx builder: $builder_name"
        docker buildx create --name "$builder_name" --use --bootstrap
    else
        docker buildx use "$builder_name"
    fi
}

build_target() {
    local target="$1"
    echo "Building target: $target"
    docker buildx bake \
        -f "$SCRIPT_DIR/docker-bake.hcl" \
        --set "*.output=type=local,dest=$OUTPUT_DIR" \
        "$target"
}

main() {
    local targets=()
    
    while [[ $# -gt 0 ]]; do
        case "$1" in
            -o|--output)
                OUTPUT_DIR="$2"
                shift 2
                ;;
            -h|--help)
                usage
                ;;
            all|amd64|arm64)
                targets+=("$1")
                shift
                ;;
            *)
                echo "Unknown option: $1" >&2
                exit 1
                ;;
        esac
    done

    [[ ${#targets[@]} -eq 0 ]] && targets=("all")

    check_buildx
    setup_builder
    
    cd "$PROJECT_ROOT"
    mkdir -p "$OUTPUT_DIR"

    for target in "${targets[@]}"; do
        case "$target" in
            all)
                build_target "binaries"
                ;;
            amd64)
                build_target "binaries-amd64"
                ;;
            arm64)
                build_target "binaries-arm64"
                ;;
        esac
    done

    echo ""
    echo "Build complete. Binaries in: $OUTPUT_DIR"
    find "$OUTPUT_DIR" -type f -name "pahole" -exec file {} \;
}

main "$@"
