#!/bin/zsh
# 用假資料畫出面板與設定視窗的淺色、深色截圖，給外觀審查用。不碰剪貼簿和歷史資料。
# 每種介面語言各一個子資料夾：<輸出資料夾>/en/、<輸出資料夾>/zh-Hant/…（同 L10n.languages）。
#   scripts/shelf-snapshot.sh <輸出資料夾> [桌布圖片]
set -euo pipefail
cd "${0:A:h}/.."
(( $# >= 1 )) || { echo "用法：$0 <輸出資料夾> [桌布圖片]" >&2; exit 2; }
out="${1:A}"
wallpaper=()
(( $# >= 2 )) && wallpaper=("${2:A}")
swift build --product ShelfSnapshot >/dev/null 2>&1 || swift build --product ShelfSnapshot
for language in en zh-Hant zh-Hans ja ko es fr de; do
  mkdir -p "$out/$language"
  "$(swift build --show-bin-path)/ShelfSnapshot" --language "$language" "$out/$language" "${wallpaper[@]}"
done
