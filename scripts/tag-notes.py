#!/usr/bin/env python3
"""把 annotated tag 的訊息取出來，當成這一版的更新內容（Release 內文、appcast 的 description）。
  tag-notes.py <tag 名稱> <輸出檔>
tag 要用 git tag -a --cleanup=verbatim -F <檔案> 建立（verbatim 才會保留 # 開頭的行）。
失敗條件（照順序）：不是 annotated tag、訊息是空的、訊息裡有 ]]>（會弄壞 appcast 的 CDATA）。
簽章的 tag（PGP、SSH）會把結尾的簽章區塊去掉並印出 ::warning::；簽章區塊的格式不認得，或未簽章的訊息裡出現簽章樣子的區塊，
一律失敗，不會默默截掉內容。訊息裡有 XML 不允許的控制字元也會失敗。
"""
import re
import subprocess
import sys


def git(*args: str) -> str:
    result = subprocess.run(["git", *args], capture_output=True, check=False)
    if result.returncode != 0:
        sys.exit(result.stderr.decode(errors="replace").strip() or f"git {' '.join(args)} 失敗")
    return result.stdout.decode("utf-8")


def main() -> None:
    if len(sys.argv) != 3:
        sys.exit("用法：tag-notes.py <tag 名稱> <輸出檔>")
    tag, out = sys.argv[1], sys.argv[2]
    ref = f"refs/tags/{tag}"

    kind = git("cat-file", "-t", ref).strip()
    if kind != "tag":
        sys.exit(f"{tag} 不是 annotated tag（現在是 {kind}）；請用 git tag -a --cleanup=verbatim -F <notes 檔案> {tag} <commit> 重建，更新內容寫在訊息裡。")

    raw = git("cat-file", "tag", ref)
    # tag 物件：標頭、空白行、訊息（簽章的 tag 結尾還有簽章區塊）。
    _, _, message = raw.partition("\n\n")
    signature = git("for-each-ref", "--format=%(contents:signature)", ref).strip()
    message = message.rstrip()
    if signature:
        # 只認結尾剛好是 PGP / SSH 的完整簽章區塊；其他格式（x509 等）不去猜，直接失敗。
        if not message.endswith(signature) or not re.fullmatch(r"-----END (PGP|SSH) SIGNATURE-----", signature.splitlines()[-1]):
            sys.exit(f"{tag} 結尾的簽章區塊格式不認得（只支援 PGP、SSH 簽章），無法安全地取出更新內容。")
        message = message[: -len(signature)]
        print(f"::warning::{tag} 是簽章的 tag，已從訊息去掉 {len(signature.splitlines())} 行簽章區塊。")
    elif re.search(r"^-----BEGIN (PGP|SSH) SIGNATURE-----$", message, re.M):
        sys.exit(f"{tag} 的訊息裡有簽章樣子的區塊，但這個 tag 沒有簽章；為了不默默截掉內容，請把那段拿掉再重建。")
    message = message.strip()

    if not message:
        sys.exit(f"{tag} 的訊息是空的；更新內容要寫在 tag 訊息裡。")
    if "]]>" in message:
        sys.exit(f"{tag} 的訊息裡不能有 ]]>（會弄壞 appcast 的 CDATA）。")

    illegal = re.search("[\x00-\x08\x0b\x0c\x0e-\x1f\ufffe\uffff]", message)
    if illegal:
        sys.exit(f"{tag} 的訊息裡有 XML 不允許的字元（U+{ord(illegal.group()):04X}），appcast 會壞掉；請拿掉。")

    with open(out, "w", encoding="utf-8") as f:
        f.write(message + "\n")


main()
