#!/bin/zsh
# 把 OhMyClipboard.app 包成 dmg：打開後是一個 Finder 視窗，左邊是 app、右邊是 Applications 捷徑，
# 背景畫著箭頭，拖過去就裝好了。輸出 build/oh-my-clipboard-<版本>.dmg。
#   scripts/make-dmg.sh               先用 bundle.sh 重新 build（不安裝），再打包
#   scripts/make-dmg.sh --skip-build  直接打包現有的 build/OhMyClipboard.app
#   scripts/make-dmg.sh --plain       不排版（不用 Finder、不畫背景），沒有圖形介面的環境用；CI=true 時自動啟用
#   scripts/make-dmg.sh --update-template  不做 dmg，只重新產生 scripts/dmg/ 的排版範本（.DS_Store 與背景圖）。
#                                     改了排版（視窗大小、圖示位置）或 dmg-background.swift 之後要跑，並 commit。
#                                     會在 build/.dmg-venv 裝 ds_store、mac_alias（需要網路）；不需要 Finder。
# --skip-build、--plain 可以一起用。--plain 不用 Finder，改用 scripts/dmg/ 裡預先排好的 .DS_Store 與背景圖，
# 同樣的 volume 名稱（oh-my-clipboard）、檔名與 .background/background.tiff 路徑，所以外觀跟排版版一樣。
# 第一次執行時 macOS 會問要不要允許終端機控制 Finder（用來排版視窗），要按允許。
# dmg 用的是本機自簽憑證，在別台 Mac 打開時一樣會被 Gatekeeper 擋，要到「隱私權與安全性」按「強制打開」。
set -euo pipefail
cd "${0:A:h}/.."

readonly APP_NAME="OhMyClipboard"
readonly APP="build/$APP_NAME.app"
readonly VOLUME_NAME="oh-my-clipboard"
readonly MOUNT_POINT="/Volumes/$VOLUME_NAME"
# 視窗內容大小與圖示中心，要跟 scripts/dmg-background.swift 一致。
readonly WIN_W=660 WIN_H=400
readonly APP_POS="165, 190" APPS_POS="495, 190"

skip_build=false
plain=false
update_template=false
[[ -n "${CI:-}" ]] && plain=true  # GitHub Actions 會設 CI=true
for arg in "$@"; do
  case "$arg" in
    --skip-build) skip_build=true ;;
    --plain) plain=true ;;
    --update-template) update_template=true ;;
    *) echo "不認得的參數：$arg" >&2; exit 1 ;;
  esac
done

# 背景圖：1x、2x 合成一個 TIFF，Retina 螢幕上才不會糊。參數：暫存資料夾、輸出路徑。
make_background() {
  swiftc -o "$1/dmg-background" scripts/dmg-background.swift
  "$1/dmg-background" "$1"
  tiffutil -cathidpicheck "$1/background.png" "$1/background@2x.png" -out "$2" 2>/dev/null
}

if $update_template; then
  [[ ! -e "$MOUNT_POINT" ]] || { echo "$MOUNT_POINT 已經掛載著，請先退出再執行" >&2; exit 1; }
  venv="build/.dmg-venv"
  if [[ ! -x "$venv/bin/python" ]]; then
    python3 -m venv "$venv"
    "$venv/bin/pip" install --quiet --require-hashes -r scripts/dmg-requirements.txt  # 版本與雜湊都釘死
  fi
  tmpl_work="$(mktemp -d)"
  tmpl_device=""
  trap '[[ -n "$tmpl_device" ]] && hdiutil detach "$tmpl_device" -force -quiet 2>/dev/null; rm -rf "$tmpl_work"' EXIT
  mkdir -p "$tmpl_work/stage/.background" scripts/dmg
  make_background "$tmpl_work" "$tmpl_work/stage/.background/background.tiff"
  hdiutil create -srcfolder "$tmpl_work/stage" -volname "$VOLUME_NAME" -fs HFS+ -format UDRW -ov "$tmpl_work/t.dmg" -quiet
  tmpl_device="$(hdiutil attach -readwrite -noverify -noautoopen -nobrowse "$tmpl_work/t.dmg" | awk '/Apple_HFS/ {print $1}')"
  "$venv/bin/python" scripts/dmg-template.py "$MOUNT_POINT" scripts/dmg/DS_Store \
    "$WIN_W" "$WIN_H" "$APP_NAME.app" "${APP_POS%%,*}" "${APP_POS##*, }" "${APPS_POS%%,*}" "${APPS_POS##*, }"
  cp "$tmpl_work/stage/.background/background.tiff" scripts/dmg/background.tiff
  echo "已更新 scripts/dmg/ 的排版範本，請 commit。"
  exit 0
fi

if ! $skip_build; then
  scripts/bundle.sh --no-install
fi
[[ -d "$APP" ]] || { echo "找不到 $APP，請先執行 scripts/bundle.sh --no-install" >&2; exit 1; }
if [[ -e "$MOUNT_POINT" ]]; then
  echo "$MOUNT_POINT 已經掛載著（可能是之前的 dmg），請先退出再執行" >&2
  exit 1
fi

version="$(plutil -extract CFBundleVersion raw "$APP/Contents/Info.plist")"
readonly OUTPUT="build/$VOLUME_NAME-$version.dmg"

work="$(mktemp -d)"
device=""
cleanup() {
  [[ -n "$device" ]] && hdiutil detach "$device" -force -quiet 2>/dev/null || true
  rm -rf "$work"
}
trap cleanup EXIT

if $plain; then
  # 沒有 Finder 可以排版：用預先排好的 .DS_Store 與背景圖（見 --update-template），直接壓成唯讀 dmg。
  [[ -f scripts/dmg/DS_Store && -f scripts/dmg/background.tiff ]] \
    || { echo "找不到 scripts/dmg/ 的排版範本，請在本機跑 scripts/make-dmg.sh --update-template" >&2; exit 1; }
  mkdir -p "$work/stage/.background"
  cp scripts/dmg/background.tiff "$work/stage/.background/background.tiff"
  cp scripts/dmg/DS_Store "$work/stage/.DS_Store"
  ditto "$APP" "$work/stage/$APP_NAME.app"
  ln -s /Applications "$work/stage/Applications"
  hdiutil create -srcfolder "$work/stage" -volname "$VOLUME_NAME" -fs HFS+ \
    -format UDZO -imagekey zlib-level=9 -ov "$OUTPUT" -quiet
else
  mkdir -p "$work/stage/.background"
  make_background "$work" "$work/stage/.background/background.tiff"

  ditto "$APP" "$work/stage/$APP_NAME.app"
  ln -s /Applications "$work/stage/Applications"

  # 先做可寫入的 dmg 讓 Finder 寫進排版（.DS_Store），多留一點空間給它。
  size_mb=$(( $(du -sm "$work/stage" | cut -f1) + 20 ))
  hdiutil create -srcfolder "$work/stage" -volname "$VOLUME_NAME" -fs HFS+ \
    -format UDRW -size "${size_mb}m" -ov "$work/rw.dmg" -quiet
  device="$(hdiutil attach -readwrite -noverify -noautoopen "$work/rw.dmg" | awk '/Apple_HFS/ {print $1}')"

  # 標題列的高度不算在內容裡，bounds 要加上去，背景圖才剛好填滿。
  osascript <<APPLESCRIPT
  tell application "Finder"
    tell disk "$VOLUME_NAME"
      open
      set current view of container window to icon view
      set toolbar visible of container window to false
      set statusbar visible of container window to false
      set pathbar visible of container window to false
      set sidebar width of container window to 0
      set bounds of container window to {200, 120, 200 + $WIN_W, 120 + $WIN_H + 32}
      set viewOptions to icon view options of container window
      set arrangement of viewOptions to not arranged
      set icon size of viewOptions to 128
      set text size of viewOptions to 13
      set background picture of viewOptions to file ".background:background.tiff"
      -- 有開「顯示隱藏檔」的 Finder 會把 .background 等項目排在左上角，app 圖示會被擠開，
      -- 所以先把它們移到視窗外（顯示隱藏檔的人會看到捲軸，其他人看不到這些項目）。
      repeat with hiddenItem in (every item of container window whose name starts with ".")
        set position of hiddenItem to {$WIN_W + 200, 100}
      end repeat
      set position of item "$APP_NAME.app" of container window to {$APP_POS}
      set position of item "Applications" of container window to {$APPS_POS}
      close
      open
      update without registering applications
      delay 1
      close
    end tell
  end tell
APPLESCRIPT

  sync
  rm -rf "$MOUNT_POINT/.fseventsd"
  hdiutil detach "$device" -quiet
  device=""

  hdiutil convert "$work/rw.dmg" -format UDZO -imagekey zlib-level=9 -ov -o "$OUTPUT" -quiet
fi
hdiutil verify "$OUTPUT" -quiet
echo "完成：$OUTPUT（$(du -h "$OUTPUT" | cut -f1)）"
