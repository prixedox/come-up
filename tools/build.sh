#!/usr/bin/env bash
# Exports the Linux and Windows builds to export/<platform>/, each named with the git commit.
#   tools/build.sh
set -euo pipefail
cd "$(dirname "$0")/.."
commit=$(git rev-parse --short HEAD)
if ! git diff --quiet HEAD; then
	commit="$commit-dirty"
fi
mkdir -p export/linux export/windows
godot --headless --export-release "Linux" "export/linux/come-up-$commit.x86_64"
godot --headless --export-release "Windows" "export/windows/come-up-$commit.exe"
ls -la export/linux export/windows
