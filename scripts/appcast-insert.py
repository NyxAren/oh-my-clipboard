#!/usr/bin/env python3
"""docs/appcast.xml 的兩個動作，本機（scripts/release.sh）和 CI 共用：
  appcast-insert.py render --version V --notes FILE --signature "sparkle:edSignature=... length=..." --url URL \
                           [--channel beta] --out ITEM.xml
  appcast-insert.py insert --appcast docs/appcast.xml --item ITEM.xml --version V
render 把一個版本的 <item> 寫成檔案；insert 把它放到 appcast 最前面（版本已經在裡面就失敗）。
CI 推 appcast 撞到別人先推時，會重新拉 main 再 insert 同一個 item 檔，不必重新簽章。
"""
import argparse
import os
import sys
from email.utils import formatdate

EMPTY_APPCAST = """<?xml version="1.0" encoding="utf-8"?>
<rss version="2.0" xmlns:sparkle="http://www.andymatuschak.org/xml-namespaces/sparkle">
  <channel>
    <title>oh-my-clipboard</title>
  </channel>
</rss>
"""
MARKER = "    <title>oh-my-clipboard</title>\n"


def render(args: argparse.Namespace) -> None:
    notes = open(args.notes, encoding="utf-8").read().strip()
    if "]]>" in notes:
        sys.exit("更新內容裡不能有 ]]>")
    channel = f"      <sparkle:channel>{args.channel}</sparkle:channel>\n" if args.channel else ""
    item = f"""    <item>
      <title>{args.version}</title>
      <sparkle:version>{args.version}</sparkle:version>
      <sparkle:shortVersionString>{args.version}</sparkle:shortVersionString>
      <sparkle:minimumSystemVersion>26.0</sparkle:minimumSystemVersion>
{channel}      <pubDate>{formatdate(usegmt=True)}</pubDate>
      <description sparkle:format="markdown"><![CDATA[
{notes}
]]></description>
      <enclosure url="{args.url}" {args.signature} type="application/octet-stream"/>
    </item>
"""
    open(args.out, "w", encoding="utf-8").write(item)


def insert(args: argparse.Namespace) -> None:
    item = open(args.item, encoding="utf-8").read()
    text = open(args.appcast, encoding="utf-8").read() if os.path.exists(args.appcast) else EMPTY_APPCAST
    if f"<sparkle:version>{args.version}</sparkle:version>" in text:
        sys.exit(f"{args.appcast} 裡已經有 {args.version} 了")
    if MARKER not in text:
        sys.exit(f"{args.appcast} 的格式跟預期的不一樣，找不到 <title>")
    # 新的放最前面。
    open(args.appcast, "w", encoding="utf-8").write(text.replace(MARKER, MARKER + item, 1))


parser = argparse.ArgumentParser()
sub = parser.add_subparsers(dest="command", required=True)
r = sub.add_parser("render")
for name in ("version", "notes", "signature", "url", "out"):
    r.add_argument(f"--{name}", required=True)
r.add_argument("--channel", default="")
r.set_defaults(run=render)
i = sub.add_parser("insert")
for name in ("appcast", "item", "version"):
    i.add_argument(f"--{name}", required=True)
i.set_defaults(run=insert)
args = parser.parse_args()
args.run(args)
