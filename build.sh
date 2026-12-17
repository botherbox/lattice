#!/bin/bash
set -eu
cd "$(dirname "$0")"
export CLANG_MODULE_CACHE_PATH="$PWD/.build/cache"
mkdir -p "$CLANG_MODULE_CACHE_PATH"
swift test --disable-sandbox --cache-path "$PWD/.build/swiftpm"
args=(--disable-sandbox --cache-path "$PWD/.build/swiftpm" -c release)
swift build "${args[@]}"
version=$(/usr/libexec/PlistBuddy -c "Print :CFBundleShortVersionString" Info.plist)
bundle="dist/${version}/Lattice.app"
app="$bundle/Contents"
mkdir -p "$app/MacOS" "$app/Resources"
xcrun actool Artwork/Lattice.icon \
  --compile "$app/Resources" \
  --output-format human-readable-text \
  --warnings --errors \
  --app-icon Lattice \
  --include-all-app-icons \
  --enable-on-demand-resources NO \
  --development-region zh-Hans \
  --target-device mac \
  --minimum-deployment-target 26.0 \
  --platform macosx \
  --output-partial-info-plist "$PWD/.build/icon-partial.plist" >/dev/null
cp "$app/Resources/Lattice.icns" Artwork/Lattice.icns
cp Info.plist "$app/"
cp "$(swift build "${args[@]}" --show-bin-path)/Launch" "$app/MacOS/Lattice"
codesign --force --sign - "$bundle"
codesign --verify --strict "$bundle"
du -sh "$bundle"
