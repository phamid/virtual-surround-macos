#!/usr/bin/env bash
# Build and launch the VirtualSurround app.
set -euo pipefail
cd "$(dirname "$0")/.."
swift build -c release
exec .build/release/VirtualSurround