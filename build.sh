#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
export CLANG_MODULE_CACHE_PATH="${CLANG_MODULE_CACHE_PATH:-${TMPDIR:-/tmp}/LumaModules}"
stage=$(mktemp -d "${TMPDIR:-/tmp}/luma-build.XXXXXXXX")
trap 'rm -rf "$stage"' EXIT
app="$stage/Luma.app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
plutil -lint Info.plist
cp Info.plist "$app/Contents/"
cp LICENSE "$app/Contents/Resources/LICENSE"
swiftc -swift-version 5 Sources/Artwork.swift Tools/main.swift -o "$stage/art"
"$stage/art" "$app/Contents/Resources/Luma.icns"
swiftc -swift-version 5 -target "$(uname -m)-apple-macosx14.0" -O -whole-module-optimization Sources/[A-Za-z]*.swift -o "$app/Contents/MacOS/Luma"
codesign --force --sign - "$app"
codesign --verify --strict --deep "$app"
if [[ -d Luma.app ]]; then
    # Never write through a mapped executable.
    tmp=$(mktemp -d "$PWD/.Luma-stage.XXXXXXXX")
    COPYFILE_DISABLE=1 ditto --norsrc --noextattr "$app" "$tmp/Luma.app"
    for file in MacOS/Luma Info.plist Resources/Luma.icns Resources/LICENSE _CodeSignature/CodeResources; do
        mv "$tmp/Luma.app/Contents/$file" "Luma.app/Contents/$file"
    done
    rmdir "$tmp"/Luma.app/Contents/{MacOS,Resources,_CodeSignature} "$tmp/Luma.app/Contents" "$tmp/Luma.app" "$tmp"
    touch Luma.app
else
    COPYFILE_DISABLE=1 ditto --norsrc --noextattr "$app" Luma.app
fi
codesign --verify --strict --deep Luma.app
echo "Built $PWD/Luma.app"
