#!/bin/zsh
# 發版的最後一步：用 Sparkle 私鑰替 dmg 簽章，把這一版加進 docs/appcast.xml（app 每天讀它檢查更新）。
#   scripts/release.sh [dmg 路徑]      預設是 build/oh-my-clipboard-<版本>.dmg
# 更新內容是 annotated tag 的訊息（Markdown），會顯示在 app 的更新視窗裡：RELEASE_NOTES 指到檔案就用它，
# 否則讀本機的 tag v<版本>（沒有的話先 git fetch --tags）。
# 版本號：有傳 dmg 路徑就從檔名取，沒傳就用 build/OhMyClipboard.app 的 CFBundleVersion（跟 make-dmg.sh 一致）。
# 簽的必須是「使用者實際會下載的那個檔案」：appcast 裡的簽章與長度要跟 Release 上的 dmg 完全一致。
# 平常由 CI（.github/workflows/release.yml）呼叫，用 SPARKLE_KEY_FILE 提供私鑰；
# CI 失敗後在本機補救時，先 gh release download 把 Release 上的 dmg 抓回來，再把它的路徑傳進來。
set -euo pipefail
cd "${0:A:h}/.."

readonly APPCAST="docs/appcast.xml"
readonly SPARKLE_BIN=".build/artifacts/sparkle/Sparkle/bin"
readonly REPOSITORY="${GITHUB_REPOSITORY:-NyxAren/oh-my-clipboard}"

[[ -x "$SPARKLE_BIN/sign_update" ]] || { echo "找不到 Sparkle 工具，請先執行 swift package resolve" >&2; exit 1; }

if [[ -n "${1:-}" ]]; then
  # 指定 dmg 時，版本號從檔名取（oh-my-clipboard-0.2.0.dmg → 0.2.0）。
  version="${${1:t}#oh-my-clipboard-}"
  version="${version%.dmg}"
else
  version="$(plutil -extract CFBundleVersion raw build/OhMyClipboard.app/Contents/Info.plist)"
fi
readonly DMG="${1:-build/oh-my-clipboard-$version.dmg}"
[[ -f "$DMG" ]] || { echo "找不到 $DMG，請先執行 scripts/make-dmg.sh（或用 gh release download 抓 Release 上的 dmg）" >&2; exit 1; }
[[ "${DMG:t}" == "oh-my-clipboard-$version.dmg" ]] || { echo "${DMG:t} 不是這一版（$version）的 dmg 檔名" >&2; exit 1; }
if [[ -n "${RELEASE_NOTES:-}" ]]; then
  NOTES="$RELEASE_NOTES"
  [[ -f "$NOTES" ]] || { echo "找不到 RELEASE_NOTES 指的檔案：$NOTES" >&2; exit 1; }
else
  NOTES="build/release-notes-$version.md"
  mkdir -p build
  python3 -I scripts/tag-notes.py "v$version" "$NOTES" \
    || { echo "更新內容讀不到：要有本機的 annotated tag v$version（git fetch --tags，或先建 tag）。" >&2; exit 1; }
fi
if [[ -f "$APPCAST" ]] && grep -q "<sparkle:version>$version</sparkle:version>" "$APPCAST"; then
  echo "$APPCAST 裡已經有 $version 了" >&2
  exit 1
fi

# 私鑰要跟 app 內建的公鑰成對，不然舊版會拒絕這個更新。
# 平常私鑰在登入鑰匙圈；CI 沒有鑰匙圈，把 generate_keys -x 匯出的檔案路徑放在 SPARKLE_KEY_FILE。
# app 內建的公鑰就是 bundle.sh 的 SPARKLE_PUBLIC_KEY。
app_key="$(sed -nE 's/^readonly SPARKLE_PUBLIC_KEY="([^"]+)".*/\1/p' scripts/bundle.sh)"
[[ -n "$app_key" ]] || { echo "讀不到 scripts/bundle.sh 的 SPARKLE_PUBLIC_KEY" >&2; exit 1; }
sign_args=()
if [[ -n "${SPARKLE_KEY_FILE:-}" ]]; then
  [[ -f "$SPARKLE_KEY_FILE" ]] || { echo "找不到 SPARKLE_KEY_FILE 指的檔案" >&2; exit 1; }
  signing_key="$(python3 scripts/ed25519-public-key.py "$SPARKLE_KEY_FILE")"
  sign_args=(--ed-key-file "$SPARKLE_KEY_FILE")
else
  signing_key="$("$SPARKLE_BIN/generate_keys" -p 2>/dev/null || true)"
fi
if [[ "$signing_key" != "$app_key" ]]; then
  echo "Sparkle 私鑰跟 app 內建的公鑰（$app_key）對不起來。" >&2
  echo "換了電腦的話，用 generate_keys -f <備份檔> 匯入原本那把；不要重新產生。" >&2
  exit 1
fi

signature="$("$SPARKLE_BIN/sign_update" "${sign_args[@]}" "$DMG")"
channel=""
[[ "$version" == *-* ]] && channel="beta"  # 預先發行版只給打開選項的人
item="build/appcast-item-$version.xml"
printf '%s' "$signature" > "build/sparkle-signature-$version.txt"

scripts/appcast-insert.py render --version "$version" --notes "$NOTES" --signature "$signature" \
  --url "https://github.com/$REPOSITORY/releases/download/v$version/${DMG:t}" --channel "$channel" --out "$item"
scripts/appcast-insert.py insert --appcast "$APPCAST" --item "$item" --version "$version"
xmllint --noout "$APPCAST"

echo "已把 $version 加進 $APPCAST（item 存在 $item）。"
if [[ -z "${CI:-}" ]]; then
  # 以下只適用於不用 CI 的本機發版；用 CI 發版時這些都由 workflow 做。
  echo "本機發版接下來："
  echo "  1. 先確認 gh workflow disable Release 已經執行（不然推 tag 會同時觸發 CI 發版）"
  echo "  2. git tag -a v$version --cleanup=verbatim -F build/notes-$version.md && git push origin v$version"
  echo "  3. 在 GitHub 用 v$version 建 Release，附上 $DMG，按 Publish$([[ -n "$channel" ]] && echo "（勾 Set as a pre-release）")"
  echo "  4. git add $APPCAST && git commit && git push origin main（Release 發布之後才推，不然 app 會找到下載不到的版本）"
  echo "  5. gh workflow enable Release"
fi
