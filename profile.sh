#!/bin/bash
set -eu
cd "$(dirname "$0")"
export CLANG_MODULE_CACHE_PATH="$PWD/.build/cache"
mkdir -p .build/profile
swift run --disable-sandbox --cache-path "$PWD/.build/swiftpm" -c release -Xswiftc -DPROFILE Launch
