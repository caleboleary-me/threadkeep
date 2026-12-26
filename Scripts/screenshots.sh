#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p .build/screenshots docs/screenshots
xcrun swiftc -D SCREENSHOTS -swift-version 5 -module-cache-path .build/cache/screenshots Sources/*.swift Scripts/Screenshots.swift -framework SwiftUI -framework AppKit -framework Contacts -lsqlite3 -o .build/screenshots/render
.build/screenshots/render "$PWD/docs/screenshots"
