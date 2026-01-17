#!/bin/bash
#
# Build orchestration script for m8c-rg35xx-knulli
# Automatically detects host architecture and selects appropriate build mode

set -e

IMAGE_NAME="m8c-knulli"
ARCH=$(uname -m)

# =============================================================================
# Detect architecture and set build configuration
# =============================================================================
configure_build() {
    case $ARCH in
    x86_64)
        echo "Detected x86_64 host - using cross-compilation mode"
        BUILD_MODE="cross"
        PLATFORM="linux/amd64"
        ;;
    arm64 | aarch64)
        echo "Detected ARM64 host - using native compilation mode"
        BUILD_MODE="native"
        PLATFORM="linux/arm64/v8"
        ;;
    *)
        echo "Unsupported architecture: $ARCH"
        exit 1
        ;;
    esac
}

# =============================================================================
# Ensure buildx builder exists
# =============================================================================
ensure_builder() {
    if ! docker buildx inspect m8c-builder >/dev/null 2>&1; then
        echo "Creating Docker buildx builder..."
        docker buildx create --name m8c-builder --driver docker-container --bootstrap
    fi
}

# =============================================================================
# Build the Docker image
# =============================================================================
build_image() {
    echo "Building Docker image (BUILD_MODE=$BUILD_MODE, PLATFORM=$PLATFORM)..."
    docker buildx build \
        --builder m8c-builder \
        --platform $PLATFORM \
        --build-arg BUILD_MODE=$BUILD_MODE \
        --load \
        -t $IMAGE_NAME \
        .

    if [ $? -ne 0 ]; then
        echo "Build failed!"
        exit 1
    fi
}

# =============================================================================
# Run the container
# =============================================================================
run_container() {
    echo "Running container..."
    mkdir -p output
    docker run --platform $PLATFORM -v $(pwd)/output:/build/compiled $IMAGE_NAME
}

# =============================================================================
# Main execution
# =============================================================================
echo "Starting build process..."
configure_build
ensure_builder
build_image
run_container

echo "Build complete! Output files are in ./output/"
