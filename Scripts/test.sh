#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p .build/tests
xcrun swiftc -swift-version 5 -module-cache-path .build/cache/tests Sources/MessageStore.swift Tests/Smoke.swift -framework Contacts -lsqlite3 -o .build/tests/smoke
.build/tests/smoke
