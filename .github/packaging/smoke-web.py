"""Smoke the extracted Linux host, not merely the build directory."""
import os
from pathlib import Path
import socket
import subprocess
import sys
import time
import urllib.error
import urllib.request

root = Path(sys.argv[1]).resolve()
for host in (
    "linux-amd64", "linux-arm64", "darwin-amd64", "darwin-arm64", "windows-amd64.exe"
):
    p = root / "host" / f"asan-studio-{host}"
    assert p.is_file() and p.stat().st_size > 0, f"Missing host: {host}"
with socket.socket() as listener:
    listener.bind(("127.0.0.1", 0))
    port = listener.getsockname()[1]
url = f"http://127.0.0.1:{port}"
env = {**os.environ, "PORT": str(port)}
with subprocess.Popen(
    [str(root / "host/asan-studio-linux-amd64")], cwd=root, env=env
) as server:
    try:
        for attempt in range(40):
            assert server.poll() is None, "Portable host exited"
            try:
                with urllib.request.urlopen(url, timeout=1) as response:
                    assert response.status == 200
                    assert response.read() == (root / "apps/admin_flutter/build/web/index.html").read_bytes()
                break
            except OSError:
                time.sleep(.25)
        else:
            raise RuntimeError("Portable host did not start")
        # The linked portable binary must bind IPv4 loopback, not all interfaces.
        with open("/proc/net/tcp", encoding="ascii") as tcp:
            listeners = [
                line.split()[1] for line in tcp.readlines()[1:]
                if line.split()[3] == "0A" and line.split()[1].endswith(f":{port:04X}")
            ]
        assert listeners == [f"0100007F:{port:04X}"], listeners
        with urllib.request.urlopen(url + "/hugo/engine.wasm", timeout=3) as response:
            assert response.status == 200 and response.read(4) == b"\x00asm"
        req = urllib.request.Request(url + "/api/github-device/code", data=b"{}", method="POST")
        try:
            urllib.request.urlopen(req, timeout=3)
        except urllib.error.HTTPError as exc:
            assert exc.code == 403, exc.code
        else:
            raise RuntimeError("Missing origin guard")
        print("Extracted Web host: HTML/embedded WASM/loopback/origin guard PASS")
    finally:
        server.terminate()
        try:
            server.wait(timeout=5)
        except subprocess.TimeoutExpired:
            server.kill()
            server.wait()
