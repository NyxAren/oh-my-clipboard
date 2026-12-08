"""appcast-insert.py 的測試：python3 -m unittest discover -s scripts -p 'test_*.py'（scripts/test.sh 會先跑）。"""
import os
import subprocess
import sys
import tempfile
import unittest
import xml.etree.ElementTree as ET

SCRIPT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "appcast-insert.py")
NS = {"sparkle": "http://www.andymatuschak.org/xml-namespaces/sparkle"}
SIGNATURE = 'sparkle:edSignature="abc" length="123"'


def run(*args: str) -> subprocess.CompletedProcess:
    return subprocess.run([sys.executable, "-I", SCRIPT, *args], capture_output=True, text=True)


class AppcastInsertTests(unittest.TestCase):
    def setUp(self) -> None:
        self.dir = tempfile.TemporaryDirectory()
        self.addCleanup(self.dir.cleanup)
        self.notes = self.path("notes.md")
        with open(self.notes, "w", encoding="utf-8") as f:
            f.write("更新內容 **粗體**\n")

    def path(self, name: str) -> str:
        return os.path.join(self.dir.name, name)

    def render(self, version: str, channel: str = "") -> ET.Element:
        out = self.path(f"item-{version}.xml")
        args = ["render", "--version", version, "--notes", self.notes, "--signature", SIGNATURE,
                "--url", f"https://example.com/{version}.dmg", "--out", out]
        if channel:
            args += ["--channel", channel]
        result = run(*args)
        self.assertEqual(result.returncode, 0, result.stderr)
        # item 是要放進 appcast 的片段，沒有自己的 namespace 宣告；包一層根元素再解析。
        with open(out, encoding="utf-8") as f:
            wrapped = f'<root xmlns:sparkle="{NS["sparkle"]}">{f.read()}</root>'
        return ET.fromstring(wrapped).find("item")

    def test_short_version_is_full_semver(self) -> None:
        # 更新視窗的「新版本」顯示的是 shortVersionString，預先發行版不能被截成 0.2.0。
        for version in ("0.2.0", "0.2.0-beta.2", "0.1.1-0.dev.5"):
            item = self.render(version)
            self.assertEqual(item.find("sparkle:version", NS).text, version)
            self.assertEqual(item.find("sparkle:shortVersionString", NS).text, version)

    def test_channel_only_for_prerelease(self) -> None:
        self.assertIsNone(self.render("0.2.0").find("sparkle:channel", NS))
        self.assertEqual(self.render("0.2.0-beta.1", "beta").find("sparkle:channel", NS).text, "beta")

    def test_enclosure_carries_signature_and_url(self) -> None:
        enclosure = self.render("0.2.0").find("enclosure")
        self.assertEqual(enclosure.get("url"), "https://example.com/0.2.0.dmg")
        self.assertEqual(enclosure.get("{%s}edSignature" % NS["sparkle"]), "abc")
        self.assertEqual(enclosure.get("length"), "123")

    def test_insert_puts_newest_first_and_rejects_duplicates(self) -> None:
        appcast = self.path("appcast.xml")
        for version in ("0.1.0", "0.2.0-beta.1"):
            self.render(version)
            result = run("insert", "--appcast", appcast, "--item", self.path(f"item-{version}.xml"), "--version", version)
            self.assertEqual(result.returncode, 0, result.stderr)
        versions = [e.text for e in ET.parse(appcast).getroot().iterfind(".//sparkle:version", NS)]
        self.assertEqual(versions, ["0.2.0-beta.1", "0.1.0"])
        again = run("insert", "--appcast", appcast, "--item", self.path("item-0.1.0.xml"), "--version", "0.1.0")
        self.assertNotEqual(again.returncode, 0)

    def test_notes_with_cdata_terminator_are_rejected(self) -> None:
        with open(self.notes, "w", encoding="utf-8") as f:
            f.write("bad ]]> notes")
        result = run("render", "--version", "0.2.0", "--notes", self.notes, "--signature", SIGNATURE,
                     "--url", "https://example.com/x.dmg", "--out", self.path("x.xml"))
        self.assertNotEqual(result.returncode, 0)


if __name__ == "__main__":
    unittest.main()
