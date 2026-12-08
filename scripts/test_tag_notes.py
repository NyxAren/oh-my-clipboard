"""tag-notes.py 的測試：在暫時的 git repo 裡建 tag（不碰真正的 repo）。"""
import os
import shutil
import subprocess
import sys
import tempfile
import unittest

SCRIPT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "tag-notes.py")
BILINGUAL = """# 0.2.0

## 新功能
- 自動更新：每天檢查一次，也可以在設定裡手動檢查。
- 支援 **日本語** 和 한국어 介面

## What's new
- Automatic updates: checked daily, or on demand in Settings.

# 這行以井字號開頭，不是註解
"""


class TagNotesTests(unittest.TestCase):
    def setUp(self) -> None:
        self.dir = tempfile.mkdtemp()
        self.addCleanup(shutil.rmtree, self.dir, True)
        self.env = {**os.environ, "GIT_AUTHOR_NAME": "t", "GIT_AUTHOR_EMAIL": "t@example.com",
                    "GIT_COMMITTER_NAME": "t", "GIT_COMMITTER_EMAIL": "t@example.com",
                    "GIT_CONFIG_GLOBAL": os.devnull, "GIT_CONFIG_SYSTEM": os.devnull}
        self.git("init", "-q")
        self.git("commit", "-q", "--allow-empty", "-m", "c1")

    def git(self, *args: str) -> subprocess.CompletedProcess:
        return subprocess.run(["git", *args], cwd=self.dir, env=self.env, capture_output=True, text=True, check=True)

    def annotate(self, tag: str, message: str, *extra: str) -> None:
        path = os.path.join(self.dir, f"{tag}.txt")
        with open(path, "w", encoding="utf-8") as f:
            f.write(message)
        self.git("tag", "-a", "--cleanup=verbatim", *extra, "-F", path, tag)

    def notes(self, tag: str) -> subprocess.CompletedProcess:
        out = os.path.join(self.dir, "out.md")
        if os.path.exists(out):
            os.remove(out)
        return subprocess.run([sys.executable, "-I", SCRIPT, tag, out], cwd=self.dir, env=self.env,
                              capture_output=True, text=True)

    def read(self) -> str:
        with open(os.path.join(self.dir, "out.md"), encoding="utf-8") as f:
            return f.read()

    def test_multiline_bilingual_markdown_survives_with_headings(self) -> None:
        self.annotate("v0.2.0", BILINGUAL)
        result = self.notes("v0.2.0")
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(self.read(), BILINGUAL.strip() + "\n")

    def test_default_cleanup_would_strip_headings(self) -> None:
        # 沒加 --cleanup=verbatim 的話 # 行會被當註解刪掉；這就是文件要求 verbatim 的原因。
        path = os.path.join(self.dir, "m.txt")
        with open(path, "w", encoding="utf-8") as f:
            f.write("# 標題\n內文\n")
        self.git("tag", "-a", "-F", path, "v0.3.0")
        self.assertEqual(self.notes("v0.3.0").returncode, 0)
        self.assertNotIn("# 標題", self.read())

    def test_lightweight_tag_is_rejected(self) -> None:
        self.git("tag", "v0.2.0")
        result = self.notes("v0.2.0")
        self.assertNotEqual(result.returncode, 0)
        self.assertIn("annotated", result.stderr)

    def test_two_annotated_tags_on_same_commit_keep_own_messages(self) -> None:
        self.annotate("v0.2.0-beta.1", "# beta\n測試版說明\n")
        self.annotate("v0.2.0", "# stable\n正式版說明\n")
        self.assertEqual(self.notes("v0.2.0-beta.1").returncode, 0)
        self.assertEqual(self.read(), "# beta\n測試版說明\n")
        self.assertEqual(self.notes("v0.2.0").returncode, 0)
        self.assertEqual(self.read(), "# stable\n正式版說明\n")

    def test_empty_message_is_rejected(self) -> None:
        self.git("tag", "-a", "--cleanup=verbatim", "-m", " ", "v0.2.0")
        result = self.notes("v0.2.0")
        self.assertNotEqual(result.returncode, 0)
        self.assertIn("空的", result.stderr)

    def test_cdata_terminator_is_rejected(self) -> None:
        self.annotate("v0.2.0", "壞掉 ]]> 的內容\n")
        result = self.notes("v0.2.0")
        self.assertNotEqual(result.returncode, 0)
        self.assertIn("]]>", result.stderr)

    def test_missing_tag_fails(self) -> None:
        self.assertNotEqual(self.notes("v9.9.9").returncode, 0)

    def test_signature_block_is_stripped(self) -> None:
        if shutil.which("ssh-keygen") is None:
            self.skipTest("沒有 ssh-keygen")
        key = os.path.join(self.dir, "key")
        subprocess.run(["ssh-keygen", "-q", "-t", "ed25519", "-N", "", "-f", key], check=True, capture_output=True)
        self.git("config", "gpg.format", "ssh")
        self.git("config", "user.signingkey", key + ".pub")
        try:
            self.annotate("v0.2.0", "# 已簽章\n內容\n", "-s")
        except subprocess.CalledProcessError as error:
            self.skipTest(f"這個環境無法用 ssh 金鑰簽 tag：{error.stderr}")
        self.assertIn("BEGIN SSH SIGNATURE", self.git("cat-file", "tag", "v0.2.0").stdout)
        result = self.notes("v0.2.0")
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(self.read(), "# 已簽章\n內容\n")
        self.assertIn("::warning::", result.stdout)
        self.assertIn("簽章", result.stdout)

    def test_unsigned_message_with_signature_lookalike_fails_instead_of_truncating(self) -> None:
        self.annotate("v0.2.0", "前面的內容\n-----BEGIN PGP SIGNATURE-----\nabc\n-----END PGP SIGNATURE-----\n後面還有字\n")
        result = self.notes("v0.2.0")
        self.assertNotEqual(result.returncode, 0)
        self.assertIn("簽章", result.stderr)
        self.assertFalse(os.path.exists(os.path.join(self.dir, "out.md")))

    def test_xml_illegal_characters_are_rejected(self) -> None:
        for index, bad in enumerate(("內容\x01結尾\n", "內容\x0b結尾\n", "內容\ufffe結尾\n", "內容\uffff結尾\n")):
            tag = f"v0.2.{index}"
            self.annotate(tag, bad)
            result = self.notes(tag)
            self.assertNotEqual(result.returncode, 0, repr(bad))
            self.assertIn("不允許", result.stderr)

    def test_tab_and_crlf_are_allowed(self) -> None:
        self.annotate("v0.2.0", "- 項目\t說明\r\n- 第二行\r\n")
        self.assertEqual(self.notes("v0.2.0").returncode, 0)


if __name__ == "__main__":
    unittest.main()
