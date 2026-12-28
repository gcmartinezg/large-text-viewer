#!/usr/bin/env bash
# Runs tests/regression.html in headless Chrome against a throwaway local server.
# Usage: tests/run.sh        (exit code 0 only when every check passes)
# Override the browser with CHROME=/path/to/chrome.
set -u

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
CHROME="${CHROME:-/Applications/Google Chrome.app/Contents/MacOS/Google Chrome}"
PORT="$(python3 -c 'import socket; s=socket.socket(); s.bind(("127.0.0.1",0)); print(s.getsockname()[1])')"

python3 -m http.server "$PORT" --bind 127.0.0.1 --directory "$ROOT" >/dev/null 2>&1 &
SERVER=$!
trap 'kill "$SERVER" 2>/dev/null' EXIT

for _ in $(seq 1 40); do
  curl -s -o /dev/null "http://127.0.0.1:$PORT/" && break
  sleep 0.25
done

DOM="$("$CHROME" --headless=new --disable-gpu --window-size=1280,800 \
  --virtual-time-budget=120000 --dump-dom \
  "http://127.0.0.1:$PORT/tests/regression.html" 2>/dev/null)"

printf '%s\n' "$DOM" \
  | sed -n '/<pre id="out">/,/<\/pre>/p' \
  | sed -e 's/<[^>]*>//g' -e 's/&lt;/</g' -e 's/&gt;/>/g' -e 's/&amp;/\&/g'
printf '%s\n' "$DOM" | grep -o 'DONE passes=[0-9]* failures=[0-9]*'

# A page that crashed before writing its summary must not count as a pass.
printf '%s\n' "$DOM" | grep -q 'data-failures="0"'
