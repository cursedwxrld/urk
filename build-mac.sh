#!/bin/bash
# Run on a Mac with Xcode. Produces Urkai.dylib for KSign.
set -e
SDK=$(xcrun --sdk iphoneos --show-sdk-path)
clang++ -arch arm64 -isysroot "$SDK" -miphoneos-version-min=14.0 \
  -fobjc-arc -dynamiclib -std=c++17 \
  -framework UIKit -framework AVFoundation -framework Foundation -framework CoreGraphics \
  -o Urkai.dylib UrkaiDylib.mm Process.mm
echo "Built: $(pwd)/Urkai.dylib"
echo "In KSign: Discord IPA → Dylibs → add Urkai.dylib → Sign"
