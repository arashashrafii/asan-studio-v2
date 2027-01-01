#!/usr/bin/env bash
set -euo pipefail
umask 077
ROOT="$(git rev-parse --show-toplevel)"
cd "$ROOT"
CACHE="$HOME/.cache/asan-preview"
test -f "$CACHE/ready"
test "$(cat "$CACHE/ready")" = "$(git rev-parse HEAD)"
test -x "$CACHE/studio"
test -f apps/admin_flutter/build/web/index.html
# Private visibility must independently be verified in the GitHub UI.
# Never accept an existing unknown server. An occupied port fails closed.
/usr/bin/python3 -I - <<'PY'
import socket
with socket.socket(socket.AF_INET,socket.SOCK_STREAM) as s:
    s.bind(('0.0.0.0',46219))
with socket.socket(socket.AF_INET6,socket.SOCK_STREAM) as s:
    s.setsockopt(socket.IPPROTO_IPV6,socket.IPV6_V6ONLY,1)
    s.bind(('::',46219))
PY
nohup timeout --signal=TERM 3600s env -i HOME="$CACHE/clean-home" PATH=/usr/bin:/bin PORT=46219 "$CACHE/studio" > "$CACHE/host.log" 2>&1 < /dev/null &
pid=$!
# Every failure after launch stops only the process started above.
trap 'kill "$pid" 2>/dev/null || true' EXIT
for i in $(seq 1 25); do
  if ! kill -0 "$pid" 2>/dev/null; then break; fi
  child="$(ps --no-headers -o pid= --ppid "$pid" | xargs)"
  # Confirm listener belongs to precisely this timeout's own studio child.
  if [[ "$child" =~ ^[0-9]+$ ]] &&
     [[ "$(readlink -f "/proc/$child/exe" 2>/dev/null || true)" == "$CACHE/studio" ]] &&
     ss -H -ltnp 'sport = :46219' | grep -Eq "pid=${child}(,|\))"; then
    for p in / /main.dart.js /hugo/engine.wasm; do
      status="$(curl -sS --max-time 5 -o /dev/null -w '%{http_code}' "http://127.0.0.1:46219$p")"
      test "$status" = 200
    done
    status="$(curl -sS --max-time 5 -o /dev/null -w '%{http_code}' http://127.0.0.1:46219/api/cloudflare-pages/accounts)"
    test "$status" = 401
    kill -0 "$pid" 2>/dev/null
    kill -0 "$child" 2>/dev/null
    echo 'Verified own preview host on http://localhost:46219; check private HTTPS access before owner handoff.'
    trap - EXIT
    exit 0
  fi
  sleep 1
done
echo 'Private preview startup failed; do not retry automatically.'
exit 1
