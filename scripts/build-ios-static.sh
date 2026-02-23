#!/bin/bash
# Build llama.cpp static library for iOS using Unix Makefiles (more reliable)

set -e

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(dirname "$SCRIPT_DIR")"
LLAMA_DIR="$PROJECT_ROOT/vendor/llama.cpp"
OUTPUT_DIR="$PROJECT_ROOT/Frameworks"

IOS_SDK=$(xcrun --sdk iphoneos --show-sdk-path)
IOS_MIN_VERSION="16.0"

echo "=== Building llama.cpp for iOS (arm64) ==="
echo "LLAMA_DIR: $LLAMA_DIR"
echo "iOS SDK: $IOS_SDK"

cd "$LLAMA_DIR"

# Clean previous builds
rm -rf build-ios-arm64 2>/dev/null || true
mkdir -p build-ios-arm64

# Configure for iOS arm64
echo "Configuring for iOS arm64..."
cmake -B build-ios-arm64 \
    -DCMAKE_SYSTEM_NAME=iOS \
    -DCMAKE_OSX_DEPLOYMENT_TARGET=$IOS_MIN_VERSION \
    -DCMAKE_OSX_ARCHITECTURES="arm64" \
    -DCMAKE_OSX_SYSROOT="$IOS_SDK" \
    -DCMAKE_BUILD_TYPE=Release \
    -DCMAKE_C_COMPILER="$(xcrun --sdk iphoneos -f clang)" \
    -DCMAKE_CXX_COMPILER="$(xcrun --sdk iphoneos -f clang++)" \
    -DCMAKE_C_FLAGS="-arch arm64 -isysroot $IOS_SDK -mios-version-min=$IOS_MIN_VERSION" \
    -DCMAKE_CXX_FLAGS="-arch arm64 -isysroot $IOS_SDK -mios-version-min=$IOS_MIN_VERSION" \
    -DBUILD_SHARED_LIBS=OFF \
    -DLLAMA_BUILD_EXAMPLES=OFF \
    -DLLAMA_BUILD_TESTS=OFF \
    -DLLAMA_BUILD_SERVER=OFF \
    -DGGML_METAL=ON \
    -DGGML_METAL_EMBED_LIBRARY=ON \
    -DGGML_BLAS=ON \
    -DGGML_OPENMP=OFF \
    -S .

# Build
echo "Building..."
cmake --build build-ios-arm64 --config Release -j$(sysctl -n hw.ncpu)

# Find and list built libraries
echo ""
echo "=== Built static libraries ==="
find build-ios-arm64 -name "*.a" -type f 2>/dev/null | while read lib; do
    echo "  $(basename $lib): $(du -h "$lib" | cut -f1)"
done

# Create combined library
echo ""
echo "=== Creating combined static library ==="
mkdir -p "$OUTPUT_DIR/ios-arm64"

# Collect all static libraries
LIBS=$(find build-ios-arm64 -name "*.a" -type f | sort -u)

# Use libtool to combine
libtool -static -o "$OUTPUT_DIR/ios-arm64/libllama-combined.a" $LIBS

echo "Combined library: $OUTPUT_DIR/ios-arm64/libllama-combined.a"
ls -lh "$OUTPUT_DIR/ios-arm64/libllama-combined.a"

# Copy headers
echo ""
echo "=== Copying headers ==="
mkdir -p "$OUTPUT_DIR/include"
cp include/llama.h "$OUTPUT_DIR/include/"
cp ggml/include/ggml.h "$OUTPUT_DIR/include/"
cp ggml/include/ggml-alloc.h "$OUTPUT_DIR/include/"
cp ggml/include/ggml-backend.h "$OUTPUT_DIR/include/"
cp ggml/include/ggml-metal.h "$OUTPUT_DIR/include/"
cp ggml/include/gguf.h "$OUTPUT_DIR/include/"

echo "Headers copied to: $OUTPUT_DIR/include/"
ls "$OUTPUT_DIR/include/"

echo ""
echo "=== Build complete ==="
echo ""
echo "To use in Xcode:"
echo "1. Add $OUTPUT_DIR/ios-arm64/libllama-combined.a to project"
echo "2. Add $OUTPUT_DIR/include to Header Search Paths"
echo "3. Link frameworks: Metal, Accelerate, Foundation"
echo "4. Add -lc++ to Other Linker Flags"
