"""Local synthetic tests for the six-asset preview gate."""
import hashlib
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest
import zipfile

SCRIPT = Path(__file__).with_name("preview-assets.py")


class AssetContract(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        self.root = Path(self.temp.name)
        self.assets = self.root / "assets"
        self.assets.mkdir()
        self.notes = self.root / "notes.md"
        self.apk = self.assets / "Asan-Studio-Android-arm64.apk"
        for name, data in {
            "Asan-Studio-Setup-1.0.0-x64.exe": b"MZsynthetic",
            "asan-studio-linux-x64-1.0.0.deb": b"!<arch>\nsynthetic",
            "asan-studio-linux-x64-1.0.0.AppImage": b"\x7fELF1234AI\x02synthetic",
            "asan-studio-macos-arm64-1.0.0.dmg": b"synthetic" + b"koly" + bytes(508),
        }.items():
            (self.assets / name).write_bytes(data)
        with zipfile.ZipFile(self.apk, "w") as apk:
            apk.writestr("AndroidManifest.xml", "synthetic")
            apk.writestr("lib/arm64-v8a/libasan_hugo.so", "synthetic")
        with zipfile.ZipFile(self.assets / "Asan-Studio-Web.zip", "w") as web:
            for path in (
                "README.txt", "start-linux.sh", "start-macos.command", "start-windows.cmd",
                "host/asan-studio-linux-amd64", "host/asan-studio-linux-arm64",
                "host/asan-studio-darwin-amd64", "host/asan-studio-darwin-arm64",
                "host/asan-studio-windows-amd64.exe",
                "apps/admin_flutter/build/web/index.html",
                "apps/admin_flutter/build/web/hugo/engine.wasm",
            ):
                web.writestr("Asan-Studio-Web/" + path, "synthetic")

    def run_gate(self, sha="f" * 40):
        return subprocess.run(
            [sys.executable, str(SCRIPT), str(self.assets), "1.0.0", sha, str(self.notes)],
            text=True, capture_output=True,
        )

    def assert_rejected(self, result):
        self.assertNotEqual(result.returncode, 0, result.stdout)
        self.assertFalse(self.notes.exists())
        self.assertTrue((self.assets / "Asan-Studio-Setup-1.0.0-x64.exe").exists())

    def test_exact_six_and_hashes(self):
        result = self.run_gate()
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(len(list(self.assets.iterdir())), 6)
        notes = self.notes.read_text()
        for asset in self.assets.iterdir():
            digest = hashlib.sha256(asset.read_bytes()).hexdigest()
            self.assertIn(f"{digest}  {asset.name}", notes)

    def test_extra_ipa(self):
        (self.assets / "wrong.ipa").write_bytes(b"extra")
        self.assert_rejected(self.run_gate())

    def test_missing_asset(self):
        self.apk.unlink()
        self.assert_rejected(self.run_gate())

    def test_empty_asset(self):
        self.apk.write_bytes(b"")
        self.assert_rejected(self.run_gate())

    def test_bad_source_sha(self):
        self.assert_rejected(self.run_gate("not-a-commit"))

    def test_mislabeled_installer(self):
        (self.assets / "asan-studio-linux-x64-1.0.0.deb").write_bytes(b"not a deb")
        self.assert_rejected(self.run_gate())

    def test_universal_apk_rejected(self):
        with zipfile.ZipFile(self.apk, "a") as apk:
            apk.writestr("lib/x86_64/libasan_hugo.so", "wrong")
        self.assert_rejected(self.run_gate())

    def test_incomplete_web_zip(self):
        with zipfile.ZipFile(self.assets / "Asan-Studio-Web.zip", "w") as web:
            web.writestr("Asan-Studio-Web/README.txt", "not a full bundle")
        self.assert_rejected(self.run_gate())


if __name__ == "__main__":
    unittest.main(verbosity=2)
