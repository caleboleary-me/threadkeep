#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
./build.sh universal
mkdir -p dist
zip="dist/Threadkeep-v1.0.0-universal.zip"
rm -f "$zip"
(cd .build/universal && /usr/bin/zip -q -r -X "../../$zip" Threadkeep.app)
(cd dist && shasum -a 256 Threadkeep-v1.0.0-universal.zip > SHA256SUMS.txt)

# Verify the exact distributable rather than the working bundle.
check="$(mktemp -d)"
trap 'rm -rf "$check"' EXIT
unzip -q "$zip" -d "$check"
codesign --verify --strict "$check/Threadkeep.app"
lipo -verify_arch arm64 x86_64 "$check/Threadkeep.app/Contents/MacOS/ExportMessages"
