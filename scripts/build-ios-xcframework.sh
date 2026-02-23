#!/bin/bash
# Simplified iOS-only xcframework build for TranslateGemma app
# Builds only iOS device (arm64) - no simulator needed for device testing

set -e

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(dirname "$SCRIPT_DIR")"
LLAMA_DIR="$PROJECT_ROOT/vendor/llama.cpp"
OUTPUT_DIR="$PROJECT_ROOT/Frameworks"

echo "=== Building llama.cpp iOS xcframework ==="
echo "LLAMA_DIR: $LLAMA_DIR"
echo "OUTPUT_DIR: $OUTPUT_DIR"

cd "$LLAMA_DIR"

# Clean previous builds
rm -rf build-ios-device build-apple
mkdir -p build-apple

# Build for iOS device (arm64)
echo "Building for iOS device (arm64)..."
cmake -B build-ios-device -G "Unix Makefiles" \
    -DCMAKE_SYSTEM_NAME=iOS \
    -DCMAKE_OSX_DEPLOYMENT_TARGET=16.0 \
    -DCMAKE_OSX_ARCHITECTURES="arm64" \
    -DCMAKE_OSX_SYSROOT=$(xcrun --sdk iphoneos --show-sdk-path) \
    -DCMAKE_BUILD_TYPE=Release \
    -DBUILD_SHARED_LIBS=OFF \
    -DLLAMA_BUILD_EXAMPLES=OFF \
    -DLLAMA_BUILD_TESTS=OFF \
    -DLLAMA_BUILD_SERVER=OFF \
    -DGGML_METAL=ON \
    -DGGML_METAL_EMBED_LIBRARY=ON \
    -DGGML_BLAS=ON \
    -DGGML_OPENMP=OFF \
    -S .

cmake --build build-ios-device --config Release -j$(sysctl -n hw.ncpu)

# List built libraries
echo "Built libraries:"
find build-ios-device -name "*.a" -type f 2>/dev/null | head -20

# Create output directory
mkdir -p "$OUTPUT_DIR"

# Create a combined static library
echo "Creating combined static library..."
mkdir -p build-apple/combined

# Find and combine all static libraries
LIBS=$(find build-ios-device -name "*.a" -type f | grep -E "(libllama|libggml)" | sort -u)
echo "Found libraries: $LIBS"

if [ -n "$LIBS" ]; then
    libtool -static -o build-apple/combined/libllama-combined.a $LIBS 2>/dev/null || {
        echo "libtool failed, trying ar instead..."
        # Alternative: use ar to create archive
        for lib in $LIBS; do
            ar -x "$lib"
        done
        ar -rcs build-apple/combined/libllama-combined.a *.o
        rm -f *.o
    }

    echo "Combined library created: $(ls -lh build-apple/combined/)"
fi

# Copy headers
echo "Copying headers..."
mkdir -p build-apple/include
cp include/llama.h build-apple/include/
cp ggml/include/*.h build-apple/include/

echo ""
echo "=== Build complete ==="
echo "Static library: $LLAMA_DIR/build-apple/combined/libllama-combined.a"
echo "Headers: $LLAMA_DIR/build-apple/include/"
echo ""
echo "To use in Xcode project:"
echo "1. Add libllama-combined.a to project"
echo "2. Add build-apple/include to Header Search Paths"
echo "3. Link frameworks: Metal, Accelerate, Foundation"
