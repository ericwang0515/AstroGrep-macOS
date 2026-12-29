#!/bin/zsh
# 執行單元測試（建置產物放在本機暫存資料夾，避開 SMB 的 xattr 問題）
set -euo pipefail
cd "$(dirname "$0")/.."
SCRATCH="${ASTROGREP_SCRATCH:-${TMPDIR:-/tmp}/AstroGrepBuild}"
swift test --disable-index-store --scratch-path "$SCRATCH" "$@"
