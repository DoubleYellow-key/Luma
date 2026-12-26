#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
export CLANG_MODULE_CACHE_PATH="${CLANG_MODULE_CACHE_PATH:-${TMPDIR:-/tmp}/LumaModules}"
temp=$(mktemp -d "${TMPDIR:-/tmp}/luma-tests.XXXXXXXX")
trap 'rm -rf "$temp"' EXIT
swiftc -swift-version 5 Sources/[A-Z]*.swift Tests/main.swift -o "$temp/checks"
"$temp/checks" "$temp"
