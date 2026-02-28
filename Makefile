# m8c-rg35xx-knulli build system
#
# Usage:
#   make           - Auto-detect architecture and build
#   make build     - Same as above
#   make cross     - Force cross-compilation (x86_64 -> ARM64)
#   make native    - Force native ARM64 build
#   make clean     - Remove build artifacts
#   make distclean - Remove artifacts and Docker builder
#
# Options:
#   M8C_REPO=owner/repo      - GitHub repository for m8c (default: laamaa/m8c)
#   M8C_VERSION=ref          - m8c git ref: tag, branch, or commit (default: v1.7.10)
#   LINUX_KERNEL_VERSION=ver - Linux kernel version (default: 4.9.170)
#
# Example:
#   make M8C_REPO=sigma/m8c M8C_VERSION=v1.8.0

IMAGE_NAME := m8c-knulli
BUILDER_NAME := m8c-builder
OUTPUT_DIR := output

# Build configuration
M8C_REPO ?= laamaa/m8c
M8C_VERSION ?= v1.7.10
LINUX_KERNEL_VERSION ?= 4.9.170

# Auto-detect architecture
UNAME_M := $(shell uname -m)
ifeq ($(UNAME_M),x86_64)
    DEFAULT_MODE := cross
    DEFAULT_PLATFORM := linux/amd64
else ifeq ($(UNAME_M),arm64)
    DEFAULT_MODE := native
    DEFAULT_PLATFORM := linux/arm64/v8
else ifeq ($(UNAME_M),aarch64)
    DEFAULT_MODE := native
    DEFAULT_PLATFORM := linux/arm64/v8
else
    $(error Unsupported architecture: $(UNAME_M))
endif

# Allow overrides
BUILD_MODE ?= $(DEFAULT_MODE)
PLATFORM ?= $(DEFAULT_PLATFORM)

.PHONY: build cross native clean distclean ensure-builder

# Default target
build: ensure-builder
	@echo "Building Docker image (BUILD_MODE=$(BUILD_MODE), PLATFORM=$(PLATFORM))..."
	@echo "m8c source: $(M8C_REPO) @ v$(M8C_VERSION)"
	docker buildx build \
		--builder $(BUILDER_NAME) \
		--platform $(PLATFORM) \
		--build-arg BUILD_MODE=$(BUILD_MODE) \
		--build-arg M8C_REPO=$(M8C_REPO) \
		--build-arg M8C_VERSION=$(M8C_VERSION) \
		--build-arg LINUX_KERNEL_VERSION=$(LINUX_KERNEL_VERSION) \
		--load \
		-t $(IMAGE_NAME) \
		.
	@echo "Running container..."
	@mkdir -p $(OUTPUT_DIR)
	docker run --platform $(PLATFORM) -v "$(PWD)/$(OUTPUT_DIR):/build/compiled" $(IMAGE_NAME)
	@echo "Build complete! Output files are in ./$(OUTPUT_DIR)/"

# Force cross-compilation
cross:
	$(MAKE) build BUILD_MODE=cross PLATFORM=linux/amd64

# Force native ARM64 build
native:
	$(MAKE) build BUILD_MODE=native PLATFORM=linux/arm64/v8

# Ensure buildx builder exists
ensure-builder:
	@if ! docker buildx inspect $(BUILDER_NAME) >/dev/null 2>&1; then \
		echo "Creating Docker buildx builder..."; \
		docker buildx create --name $(BUILDER_NAME) --driver docker-container --bootstrap; \
	fi

# Remove build artifacts
clean:
	rm -rf $(OUTPUT_DIR)
	-docker rmi $(IMAGE_NAME) 2>/dev/null

# Remove everything including Docker builder
distclean: clean
	-docker buildx rm $(BUILDER_NAME) 2>/dev/null
