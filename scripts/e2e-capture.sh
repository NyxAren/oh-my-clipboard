#!/bin/zsh
# 擷取的端到端測試：跑真正的 app 執行檔，但只看一個具名的私有剪貼簿、寫進暫存 DB。
# 不碰 NSPasteboard.general，也不碰使用者的歷史資料；跑完會關掉 app、清掉暫存檔。
#   scripts/e2e-capture.sh
set -euo pipefail
cd "${0:A:h}/.."

swift build --product OhMyClipboard >/dev/null 2>&1 || swift build --product OhMyClipboard
readonly BIN="$(swift build --show-bin-path)/OhMyClipboard"
readonly WORK="$(mktemp -d "${TMPDIR:-/tmp}/oh-my-clipboard-e2e.XXXXXX")"
readonly DB="$WORK/clips.sqlite"
readonly BOARD="oh-my-clipboard-e2e-$$"
app_pid=""

cleanup() {
  [[ -n "$app_pid" ]] && kill "$app_pid" 2>/dev/null && wait "$app_pid" 2>/dev/null
  osascript -l JavaScript -e "ObjC.import('AppKit'); \$.NSPasteboard.pasteboardWithName('$BOARD').releaseGlobally" >/dev/null 2>&1 || true
  rm -rf "$WORK"
}
trap cleanup EXIT

# 寫入私有剪貼簿。參數：類型=內容 …（同一個 item）
put() {
  local js="ObjC.import('AppKit'); var pb = \$.NSPasteboard.pasteboardWithName('$BOARD'); pb.clearContents; var item = \$.NSPasteboardItem.alloc.init;"
  local pair
  for pair in "$@"; do
    js+=" item.setStringForType($(printf '%s' "${pair#*=}" | python3 -c 'import json,sys; print(json.dumps(sys.stdin.read()))'), '${pair%%=*}');"
  done
  js+=" pb.writeObjects(\$([item]));"
  osascript -l JavaScript -e "$js" >/dev/null
  sleep 1.2  # watcher 每 0.3 秒看一次、要連續兩輪一樣才讀，留足時間
}

"$BIN" --watch-pasteboard "$BOARD" --db "$DB" &
app_pid=$!
for _ in {1..50}; do [[ -f "$DB" ]] && break; sleep 0.1; done
[[ -f "$DB" ]] || { echo "FAIL: app 沒有建立資料庫" >&2; exit 1; }
sleep 0.5

put "public.utf8-plain-text=e2e 中文 hello"
put "public.utf8-plain-text=https://example.com/e2e"
put "public.utf8-plain-text=hunter2" "org.nspasteboard.ConcealedType="
put "public.rtf={\\rtf1\\ansi \\b bold e2e}" "public.utf8-plain-text=bold e2e"
put "public.utf8-plain-text=e2e 中文 hello" "org.nspasteboard.source=com.example.e2e"
# 瀏覽器擴充功能複製密碼、隨後清空剪貼簿（Safari 寫空字串）：剛記下的那筆要被刪掉。
put "public.utf8-plain-text=pw-e2e-cleared" "org.nspasteboard.source=com.apple.Safari"
put "public.utf8-plain-text="

kill "$app_pid"; wait "$app_pid" 2>/dev/null || true; app_pid=""
output="$("$BIN" --dump --db "$DB")"
print -r -- "$output"

fail=0
expect() { grep -qE -- "$1" <<<"$output" || { echo "FAIL: 找不到 $1" >&2; fail=1; }; }
expect '^共 3 筆'
expect 'text +.*×2 .*com\.example\.e2e  e2e 中文 hello$'
expect 'link +.*×1 .*https://example\.com/e2e$'
expect 'rich +.*×1 .*bold e2e$'
if grep -q hunter2 <<<"$output"; then echo "FAIL: Concealed 內容被記錄了" >&2; fail=1; fi
if grep -q pw-e2e-cleared <<<"$output"; then echo "FAIL: 瀏覽器清空剪貼簿後，剛記下的那筆沒被刪掉" >&2; fail=1; fi
search="$("$BIN" --dump --db "$DB" --query "中文")"
grep -q '^共 3 筆，顯示最近 1 筆' <<<"$search" || { echo "FAIL: 搜尋「中文」結果不對：$search" >&2; fail=1; }

# 看私有剪貼簿的測試一定要給暫存 DB：沒給 --db 就要拒絕啟動，絕不寫進使用者真正的歷史。
if "$BIN" --watch-pasteboard "$BOARD-nodb" >/dev/null 2>&1; then echo "FAIL: 沒給 --db 也照樣啟動" >&2; fail=1; fi

# --dump 只讀：指到不是資料庫的檔案要報錯，而且不能動到那個檔案。
print -n "not a database" > "$WORK/notes.txt"
if "$BIN" --dump --db "$WORK/notes.txt" >/dev/null 2>&1; then echo "FAIL: --dump 讀非資料庫檔案沒有報錯" >&2; fail=1; fi
[[ "$(<"$WORK/notes.txt")" == "not a database" && -z "$(find "$WORK" -name 'notes.txt?*')" ]] \
  || { echo "FAIL: --dump 動到了非資料庫檔案：$(ls "$WORK")" >&2; fail=1; }

(( fail == 0 )) && echo "PASS: e2e capture"
exit $fail
