#!/bin/zsh
# 跑 swift test。Command Line Tools 的 swiftbuild 做增量編譯時會漏掉 TestingMacros 外掛路徑
# （錯誤訊息：plugin for module 'TestingMacros' not found），這裡手動補上。
set -euo pipefail
cd "${0:A:h}/.."
plugins="$(dirname "$(xcrun --find swift)")/../lib/swift/host/plugins/testing"
# 發版腳本（appcast 產生）的 Python 測試先跑，失敗就不往下。
python3 -I -m unittest discover -s scripts -p 'test_*.py'
exec swift test -Xswiftc -plugin-path -Xswiftc "$plugins" "$@"
