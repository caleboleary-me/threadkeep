#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
arch="${1:-universal}"
case "$arch" in
  arm64|x86_64) architectures=("$arch");;
  universal) architectures=(arm64 x86_64);;
  *) echo "Usage: $0 [universal|arm64|x86_64]" >&2; exit 2;;
esac
sdk="${SDKROOT:-$(xcrun --sdk macosx --show-sdk-path)}"
app="$PWD/.build/$arch/Threadkeep.app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources" "$PWD/.build/cache"
for cpu in "${architectures[@]}"; do
  mkdir -p "$PWD/.build/$cpu"
  xcrun swiftc -module-cache-path "$PWD/.build/cache/$cpu" -sdk "$sdk" \
    -swift-version 5 -O -target "$cpu-apple-macosx14.0" Sources/*.swift \
    -o "$PWD/.build/$cpu/Threadkeep-bin" -framework SwiftUI -framework AppKit -framework Contacts -lsqlite3
done
exe="$app/Contents/MacOS/ExportMessages"
if [[ "$arch" == universal ]]; then
  lipo -create .build/arm64/Threadkeep-bin .build/x86_64/Threadkeep-bin -output "$exe"
else
  cp ".build/$arch/Threadkeep-bin" "$exe"
fi
cp Resources/Info.plist "$app/Contents/"
cp Assets/Threadkeep.icns LICENSE "$app/Contents/Resources/"
xattr -cr "$app"
codesign --force --sign "${SIGN_IDENTITY:--}" --identifier local.messageexporter "$app"
codesign --verify --strict "$app"
lipo -archs "$exe"
echo "Built: $app"
