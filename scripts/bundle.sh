#!/bin/zsh
# 組出 OhMyClipboard.app、用本機自簽憑證簽章，安裝到 ~/Applications 並重新啟動。
#   scripts/bundle.sh               build release、安裝、啟動
#   scripts/bundle.sh --no-install  只組 build/OhMyClipboard.app，不安裝
set -euo pipefail
cd "${0:A:h}/.."

readonly APP_NAME="OhMyClipboard"
readonly BUNDLE_ID="com.ohmyclipboard.OhMyClipboard"
readonly SIGN_IDENTITY="${SIGN_IDENTITY:-oh-my-clipboard Local Signing}"
# 版本號怎麼決定（不要改檔案，改 tag）：
#   1. 環境變數 VERSION（CI 從 tag 帶進來；也可以用來測更新流程）
#   2. HEAD 剛好有 v* tag：用 tag 去掉 v（同一個 commit 有多個 tag 時，優先選正式版）
#   3. 否則是開發版（N = 最近那個 tag 之後的 commit 數）。照 semver，數字識別字排在文字識別字前面：
#      最近的 tag 是正式版 X.Y.Z   → X.Y.(Z+1)-0.dev.N   例：v0.1.0 之後 5 個 commit → 0.1.1-0.dev.5
#      最近的 tag 是預先發行版     → <tag>.dev.N          例：v0.2.0-beta.1 之後 3 個 → 0.2.0-beta.1.dev.3
#      完全沒有 tag                → 0.0.0-0.dev.<commit 總數>
#      順序：0.1.0 < 0.1.1-0.dev.5 < 0.1.1-alpha < -beta < -rc < 0.1.1；0.2.0-beta.1 < 0.2.0-beta.1.dev.3 < 0.2.0-beta.2。
#      所以開發版比它根據的版本新，又不會比之後要發的版本新，Sparkle 不會叫你「更新」回去，也看得到真的新版。
resolve_version() {
  if [[ -n "${VERSION:-}" ]]; then print -r -- "$VERSION"; return; fi
  local tags tag candidate
  tags=("${(@f)$(git tag --points-at HEAD --list 'v[0-9]*' 2>/dev/null)}")
  tags=(${tags:#})
  if (( ${#tags} )); then
    tag="${tags[-1]}"
    for candidate in $tags; do [[ "$candidate" == *-* ]] || { tag="$candidate"; break; }; done  # 正式版優先
    print -r -- "${tag#v}"; return
  fi
  local last core pre x y z count
  if last="$(git describe --tags --abbrev=0 --match 'v[0-9]*' 2>/dev/null)"; then
    count="$(git rev-list --count "$last"..HEAD)"
    core="${last#v}"; core="${core%%+*}"
    pre=""; [[ "$core" == *-* ]] && pre="${core#*-}"
    core="${core%%-*}"
    x="${${(@s:.:)core}[1]:-0}"; y="${${(@s:.:)core}[2]:-0}"; z="${${(@s:.:)core}[3]:-0}"
    [[ "$x$y$z" =~ '^[0-9]+$' ]] || { echo "看不懂 tag「$last」的版本號" >&2; return 1; }
    if [[ -n "$pre" ]]; then
      print -r -- "$x.$y.$z-$pre.dev.$count"      # 預先發行版之後：0.2.0-beta.1.dev.3（在 beta.1 之後、beta.2 之前）
    else
      print -r -- "$x.$y.$((z + 1))-0.dev.$count"  # 正式版之後：0.1.1-0.dev.5（比 0.1.0 新、比 0.1.1-alpha 舊）
    fi
  else
    print -r -- "0.0.0-0.dev.$(git rev-list --count HEAD 2>/dev/null || echo 0)"
  fi
}
version_value="$(resolve_version)"  # 先放變數：readonly 一起寫會吃掉函式的失敗狀態
readonly VERSION="$version_value"
readonly CONFIG="${CONFIG:-release}"
readonly OUT="build/$APP_NAME.app"
# Sparkle 檢查更新的 appcast（GitHub Pages）。本機測試更新流程時可以用 FEED_URL 換成自己架的。
readonly FEED_URL="${FEED_URL:-https://nyxaren.github.io/oh-my-clipboard/appcast.xml}"
# Sparkle 驗證更新檔用的公鑰；私鑰在登入鑰匙圈（generate_keys），弄丟就沒辦法再發自動更新。
readonly SPARKLE_PUBLIC_KEY="TngLqwktuuFT/YBjJ0Q8G279GS9U9NXpO8mKRJtBG+8="
readonly INSTALLED="$HOME/Applications/$APP_NAME.app"

# CFBundleShortVersionString（使用者看到的：Finder 的「取得資訊」、Sparkle 更新視窗的「目前版本」）和
# CFBundleVersion（Sparkle 拿它跟 appcast 比）都寫完整版本號（含 -beta.1、-dev.5）。非 App Store 的 app 不受「三段數字」的限制。
if [[ ! "$VERSION" =~ '^[0-9]+\.[0-9]+\.[0-9]+(-[0-9A-Za-z-]+(\.[0-9A-Za-z-]+)*)?$' ]]; then
  echo "VERSION「$VERSION」格式不對，要像 0.2.0 或 0.2.0-beta.1" >&2
  exit 1
fi

if ! security find-identity -p codesigning | grep -q "\"$SIGN_IDENTITY\""; then
  echo "找不到簽章身分「$SIGN_IDENTITY」，請先執行 scripts/make-cert.sh" >&2
  exit 1
fi

swift build -c "$CONFIG" --product "$APP_NAME"
bin_dir="$(swift build -c "$CONFIG" --show-bin-path)"

rm -rf "$OUT"
mkdir -p "$OUT/Contents/MacOS" "$OUT/Contents/Resources" "$OUT/Contents/Frameworks"
cp "$bin_dir/$APP_NAME" "$OUT/Contents/MacOS/$APP_NAME"
# SwiftPM 只設了 @loader_path（執行檔旁邊）；app 裡的 framework 放在 Contents/Frameworks。
install_name_tool -add_rpath @executable_path/../Frameworks "$OUT/Contents/MacOS/$APP_NAME"
ditto "$bin_dir/Sparkle.framework" "$OUT/Contents/Frameworks/Sparkle.framework"
# 兩個 XPC 服務只有 sandbox 的 app 需要。
rm -rf "$OUT/Contents/Frameworks/Sparkle.framework/Versions/B/XPCServices" "$OUT/Contents/Frameworks/Sparkle.framework/XPCServices"
cp Resources/AppIcon.icns "$OUT/Contents/Resources/AppIcon.icns"
# Sparkle 是 MIT（加上它內含的幾個第三方元件的授權），散布時要附上授權全文；framework 裡沒有，從 SwiftPM 的 artifact 複製。
sparkle_license=".build/artifacts/sparkle/Sparkle/LICENSE"
[[ -f "$sparkle_license" ]] || { echo "找不到 $sparkle_license（Sparkle 的授權檔）" >&2; exit 1; }
cp "$sparkle_license" "$OUT/Contents/Resources/Sparkle-LICENSE.txt"
# 介面翻譯在 SwiftPM 產生的資源 bundle 裡；Bundle.module 會到 Contents/Resources 找它，少了會直接當掉。
cp -R "$bin_dir/${APP_NAME}_ClipMac.bundle" "$OUT/Contents/Resources/"

cat > "$OUT/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>CFBundleIdentifier</key><string>$BUNDLE_ID</string>
  <key>CFBundleName</key><string>$APP_NAME</string>
  <key>CFBundleDisplayName</key><string>oh-my-clipboard</string>
  <key>CFBundleExecutable</key><string>$APP_NAME</string>
  <key>CFBundleIconFile</key><string>AppIcon</string>
  <key>CFBundleDevelopmentRegion</key><string>en</string>
  <!-- 資源 bundle 的語言受主程式限制：這裡沒列的語言，系統不會挑（同 L10n.languages）。 -->
  <key>CFBundleLocalizations</key><array><string>en</string><string>zh-Hant</string><string>zh-Hans</string><string>ja</string><string>ko</string><string>es</string><string>fr</string><string>de</string></array>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>CFBundleShortVersionString</key><string>$VERSION</string>
  <key>CFBundleVersion</key><string>$VERSION</string>
  <key>SUFeedURL</key><string>$FEED_URL</string>
  <key>SUPublicEDKey</key><string>$SPARKLE_PUBLIC_KEY</string>
  <!-- 預設就每天檢查，不讓 Sparkle 第二次啟動時再問一次 -->
  <key>SUEnableAutomaticChecks</key><true/>
  <key>LSMinimumSystemVersion</key><string>26.0</string>
  <key>LSUIElement</key><true/>
  <key>NSHighResolutionCapable</key><true/>
</dict>
</plist>
PLIST
plutil -lint -s "$OUT/Contents/Info.plist"

# 由內而外簽：Sparkle 裡的 Autoupdate、Updater.app、framework 本身，最後才是整個 app。
sparkle="$OUT/Contents/Frameworks/Sparkle.framework"
codesign --force --sign "$SIGN_IDENTITY" "$sparkle/Versions/B/Autoupdate"
codesign --force --sign "$SIGN_IDENTITY" "$sparkle/Versions/B/Updater.app"
codesign --force --sign "$SIGN_IDENTITY" "$sparkle"
codesign --force --sign "$SIGN_IDENTITY" --identifier "$BUNDLE_ID" "$OUT"
codesign --verify --strict --deep "$OUT"
echo "簽章完成：$(codesign -d -r- "$OUT" 2>&1 | grep designated)"

[[ "${1:-}" == "--no-install" ]] && exit 0

pkill -x "$APP_NAME" || true
for _ in {1..20}; do pgrep -x "$APP_NAME" >/dev/null || break; sleep 0.1; done
mkdir -p "${INSTALLED:h}"
rm -rf "$INSTALLED"
ditto "$OUT" "$INSTALLED"
open "$INSTALLED"
echo "已安裝並啟動：$INSTALLED"
