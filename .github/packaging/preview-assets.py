"""Fail closed if the public preview asset matrix is incomplete or excessive."""
import hashlib
from pathlib import Path
import re
import sys
import zipfile

directory, version, source_sha, notes = sys.argv[1:]
root = Path(directory)
if not re.fullmatch(r"[0-9]+\.[0-9]+\.[0-9]+", version):
    raise SystemExit("Invalid build version")
if not re.fullmatch(r"[0-9a-f]{40}", source_sha):
    raise SystemExit("Invalid source SHA")
expected = {
    f"Asan-Studio-Setup-{version}-x64.exe": "Asan-Studio-Windows-x64-Setup.exe",
    f"asan-studio-linux-x64-{version}.deb": "Asan-Studio-Linux-x64.deb",
    f"asan-studio-linux-x64-{version}.AppImage": "Asan-Studio-Linux-x64.AppImage",
    f"asan-studio-macos-arm64-{version}.dmg": "Asan-Studio-macOS-arm64.dmg",
    "Asan-Studio-Android-arm64.apk": "Asan-Studio-Android-arm64.apk",
    "Asan-Studio-Web.zip": "Asan-Studio-Web.zip",
}
actual = {p.name for p in root.iterdir()}
if actual != set(expected):
    raise SystemExit(f"Invalid assets; missing={sorted(set(expected)-actual)}, extra={sorted(actual-set(expected))}")
def validate_format(path, final):
    """Reject accidentally renamed or substituted containers before draft staging."""
    with path.open("rb") as file:
        head = file.read(16)
        if final.endswith(".dmg"):
            if path.stat().st_size < 512:
                raise SystemExit(f"Invalid DMG: {path.name}")
            file.seek(-512, 2)
            if file.read(4) != b"koly":
                raise SystemExit(f"Invalid DMG: {path.name}")
        elif final.endswith(".exe") and not head.startswith(b"MZ"):
            raise SystemExit(f"Invalid Windows installer: {path.name}")
        elif final.endswith(".deb") and not head.startswith(b"!<arch>\n"):
            raise SystemExit(f"Invalid DEB: {path.name}")
        elif final.endswith(".AppImage") and not (
            head.startswith(b"\x7fELF") and head[8:11] == b"AI\x02"
        ):
            raise SystemExit(f"Invalid Type-2 AppImage: {path.name}")
    if final.endswith((".apk", ".zip")):
        try:
            with zipfile.ZipFile(path) as archive:
                names = set(archive.namelist())
                if final.endswith(".apk"):
                    abis = {n.split("/")[1] for n in names if n.startswith("lib/") and n.endswith(".so")}
                    if abis != {"arm64-v8a"} or not {
                        "AndroidManifest.xml", "lib/arm64-v8a/libasan_hugo.so"
                    } <= names:
                        raise SystemExit("Android package does not match ARM64-only contract")
                else:
                    required = {
                        "README.txt", "start-linux.sh", "start-macos.command", "start-windows.cmd",
                        "host/asan-studio-linux-amd64", "host/asan-studio-linux-arm64",
                        "host/asan-studio-darwin-amd64", "host/asan-studio-darwin-arm64",
                        "host/asan-studio-windows-amd64.exe",
                        "apps/admin_flutter/build/web/index.html",
                        "apps/admin_flutter/build/web/hugo/engine.wasm",
                    }
                    if not {f"Asan-Studio-Web/{name}" for name in required} <= names:
                        raise SystemExit("Incomplete portable Web ZIP")
        except zipfile.BadZipFile as exc:
            raise SystemExit(f"Invalid ZIP container: {path.name}") from exc


# Validate all candidates before making any rename.
for original, final in expected.items():
    p = root / original
    if not p.is_file() or p.is_symlink() or p.stat().st_size == 0:
        raise SystemExit(f"Invalid asset: {original}")
    validate_format(p, final)
for original, final in expected.items():
    if original != final:
        (root / original).rename(root / final)
lines = [
    "# Asan Studio — Preview (not stable)",
    f"Source commit: `{source_sha}`. Internal build version: {version}.",
    "",
    "| Platform | Download |",
    "| --- | --- |",
    "| Windows x64 | Asan-Studio-Windows-x64-Setup.exe |",
    "| Ubuntu/Debian x64 | Asan-Studio-Linux-x64.deb |",
    "| Linux x64 (portable; distro compatibility varies) | Asan-Studio-Linux-x64.AppImage |",
    "| macOS Apple Silicon | Asan-Studio-macOS-arm64.dmg |",
    "| Android ARM64 only | Asan-Studio-Android-arm64.apk |",
    "| Web (extract, run local host launcher, open browser) | Asan-Studio-Web.zip |",
    "",
    "Windows and macOS previews are not production-signed/notarized. Android",
    "updates require the same signing certificate as the installed app; do not",
    "uninstall an existing app without backing up local content. This is not an",
    "iOS or Play Store distribution. GitHub adds source archives automatically.",
    "",
    "## SHA-256 (download integrity)",
    "```",
]
for path in sorted(root.iterdir()):
    with path.open("rb") as data:
        digest = hashlib.file_digest(data, "sha256").hexdigest()
    lines.append(f"{digest}  {path.name}")
lines.append("```")
Path(notes).write_text("\n".join(lines) + "\n", encoding="utf-8")
print("Six exact preview assets verified:", ", ".join(sorted(p.name for p in root.iterdir())))
