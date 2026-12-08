#!/bin/zsh
# 把登入鑰匙圈裡的簽章身分「oh-my-clipboard Local Signing」匯出，直接設成 GitHub Actions 的 secret
# （SIGNING_CERT_P12、SIGNING_CERT_PASSWORD），不會留下檔案。整個專案只需要在設定 CI 時跑一次。
#   scripts/export-signing-cert.sh <owner>/<repo>
# 會跳出鑰匙圈的授權視窗（匯出私鑰），要按允許。
# security export 沒辦法只匯出單一身分，所以匯出整個登入鑰匙圈的身分，用 pipe 交給篩選程式，
# 只有我們的那一張會寫到暫存資料夾（權限 700，結束時刪除），其他身分的私鑰不會落地。
set -euo pipefail

readonly CERT_NAME="oh-my-clipboard Local Signing"
readonly KEYCHAIN="${KEYCHAIN:-$HOME/Library/Keychains/login.keychain-db}"
repo="${1:?用法：scripts/export-signing-cert.sh <owner>/<repo>}"

work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
chmod 700 "$work"

all_pass="$(/usr/bin/openssl rand -hex 16)"

# 從 PEM 裡挑出憑證名稱符合的那張，再找公鑰相同的私鑰；其他身分只經過 pipe，不會寫到硬碟。
select_identity=$(cat <<'PYTHON'
import os, re, subprocess, sys

name, work = os.environ["CERT_NAME"], os.environ["WORK"]
text = sys.stdin.read()
pems = [m.group(0) for m in re.finditer(r"-----BEGIN ([A-Z ]+)-----.*?-----END \1-----\n", text, re.S)]

def run(args, data):
    return subprocess.run(["/usr/bin/openssl", *args], input=data.encode(), capture_output=True, check=True).stdout.decode()

certs = [p for p in pems if "CERTIFICATE" in p.split("\n")[0]]
keys = [p for p in pems if "PRIVATE KEY" in p.split("\n")[0]]
target = next((c for c in certs if name in run(["x509", "-noout", "-subject"], c)), None)
if target is None:
    sys.exit(f"登入鑰匙圈裡找不到「{name}」的憑證（先跑 scripts/make-cert.sh？）")
pub = run(["x509", "-noout", "-pubkey"], target)
key = next((k for k in keys if run(["pkey", "-pubout"], k) == pub), None)
if key is None:
    sys.exit("找到憑證，但匯出的內容裡沒有對應的私鑰")
open(f"{work}/cert.pem", "w").write(target)
open(f"{work}/key.pem", "w").write(key)
PYTHON
)

security export -k "$KEYCHAIN" -t identities -f pkcs12 -P "$all_pass" \
  | /usr/bin/openssl pkcs12 -passin "pass:$all_pass" -nodes 2>/dev/null \
  | env CERT_NAME="$CERT_NAME" WORK="$work" python3 -I -c "$select_identity"

out_pass="$(/usr/bin/openssl rand -hex 16)"
# 用系統的 LibreSSL 包：Homebrew 的 OpenSSL 3 預設的 p12 加密方式，macOS 的 security import 讀不了。
/usr/bin/openssl pkcs12 -export -name "$CERT_NAME" -inkey "$work/key.pem" -in "$work/cert.pem" \
  -out "$work/id.p12" -passout "pass:$out_pass"

base64 < "$work/id.p12" | tr -d '\n' | gh secret set SIGNING_CERT_P12 --repo "$repo"
printf '%s' "$out_pass" | gh secret set SIGNING_CERT_PASSWORD --repo "$repo"
echo "已設定 $repo 的 SIGNING_CERT_P12、SIGNING_CERT_PASSWORD。"
