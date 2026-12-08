#!/bin/zsh
# 建立本機自簽的程式碼簽章憑證並匯入 login keychain，整台機器只需要跑一次。
# 簽章身分固定，「輔助使用」的 TCC 授權才不會因為重新 build 而失效。
# 憑證不需要設成「信任」：codesign 照樣能簽，designated requirement 綁的是憑證雜湊。
#
# 移除：security delete-identity -c "oh-my-clipboard Local Signing"
set -euo pipefail

readonly NAME="oh-my-clipboard Local Signing"
readonly KEYCHAIN="${KEYCHAIN:-$HOME/Library/Keychains/login.keychain-db}"

if security find-identity -p codesigning "$KEYCHAIN" | grep -q "\"$NAME\""; then
  echo "已經有「$NAME」，不需要重建。"
  exit 0
fi

work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT

cat > "$work/cert.cnf" <<CNF
[ req ]
distinguished_name = dn
x509_extensions = ext
prompt = no
[ dn ]
CN = $NAME
[ ext ]
basicConstraints = critical, CA:false
keyUsage = critical, digitalSignature
extendedKeyUsage = critical, codeSigning
subjectKeyIdentifier = hash
CNF

# 一定要用系統內建的 /usr/bin/openssl（LibreSSL）：Homebrew 的 OpenSSL 3 預設的 p12 加密方式
# security import 讀不了。
/usr/bin/openssl req -x509 -newkey rsa:2048 -nodes -days 3650 \
  -config "$work/cert.cnf" -keyout "$work/key.pem" -out "$work/cert.pem" 2>/dev/null
pass="$(/usr/bin/openssl rand -hex 16)"
/usr/bin/openssl pkcs12 -export -name "$NAME" \
  -inkey "$work/key.pem" -in "$work/cert.pem" -out "$work/id.p12" -passout "pass:$pass"

# -T 讓 codesign 使用私鑰時不必每次詢問。
security import "$work/id.p12" -k "$KEYCHAIN" -P "$pass" -T /usr/bin/codesign

security find-identity -p codesigning "$KEYCHAIN" | grep "\"$NAME\""
echo "完成。上面顯示 CSSMERR_TP_NOT_TRUSTED 是正常的。"
