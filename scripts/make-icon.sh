#!/bin/zsh
# 重新產生 app 圖示 Resources/AppIcon.icns（改了 scripts/app-icon.swift 才需要跑）。
# 產出的 .icns 有進 git，bundle.sh 直接複製，平常打包不用重畫。
set -euo pipefail
cd "${0:A:h}/.."

work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT

swiftc -O -o "$work/app-icon" scripts/app-icon.swift
"$work/app-icon" "$work/AppIcon.iconset"
mkdir -p Resources
iconutil -c icns -o Resources/AppIcon.icns "$work/AppIcon.iconset"
echo "已產生 Resources/AppIcon.icns（$(du -h Resources/AppIcon.icns | cut -f1)）"
