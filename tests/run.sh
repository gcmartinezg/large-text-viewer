#!/usr/bin/env bash
# Runs tests/regression.html in headless Chrome against a throwaway local server
# on 127.0.0.1. No external requests.
#
# Usage: tests/run.sh
#   CHROME=/path/to/chrome   browser to use (default: first usual location found)
#   TIMEOUT=120              real-time limit in seconds for the browser run
#
# Exit codes: 0 every check passed
#             1 a check failed, or no checks ran, or the page never finished
#             2 setup problem (no browser found, server did not start)
#             3 the browser run timed out
set -u

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
TIMEOUT="${TIMEOUT:-120}"

find_chrome() {
  if [ -n "${CHROME:-}" ]; then echo "$CHROME"; return; fi
  local candidate
  for candidate in \
      "/Applications/Google Chrome.app/Contents/MacOS/Google Chrome" \
      google-chrome google-chrome-stable chromium chromium-browser chrome; do
    if [ -x "$candidate" ]; then echo "$candidate"; return; fi
    if command -v "$candidate" >/dev/null 2>&1; then command -v "$candidate"; return; fi
  done
}

CHROME_BIN="$(find_chrome)"
if [ -z "$CHROME_BIN" ] || [ ! -x "$CHROME_BIN" ]; then
  echo "error: no Chrome found. Set CHROME=/path/to/chrome" >&2
  exit 2
fi

WORK="$(mktemp -d)"
SERVER=""
WATCHDOG=""
cleanup() {
  # Reaping with wait keeps bash from printing "Terminated" job notices.
  if [ -n "$SERVER" ]; then kill "$SERVER" 2>/dev/null; wait "$SERVER" 2>/dev/null; fi
  if [ -n "$WATCHDOG" ]; then kill "$WATCHDOG" 2>/dev/null; wait "$WATCHDOG" 2>/dev/null; fi
  rm -rf "$WORK"
}
trap cleanup EXIT

PORT="$(python3 -c 'import socket; s=socket.socket(); s.bind(("127.0.0.1",0)); print(s.getsockname()[1])')"
python3 -m http.server "$PORT" --bind 127.0.0.1 --directory "$ROOT" >/dev/null 2>&1 &
SERVER=$!

UP=0
for _ in $(seq 1 40); do
  if curl -s -o /dev/null "http://127.0.0.1:$PORT/"; then UP=1; break; fi
  sleep 0.25
done
if [ "$UP" -ne 1 ]; then
  echo "error: the local test server did not start on 127.0.0.1:$PORT" >&2
  exit 2
fi

"$CHROME_BIN" --headless=new --disable-gpu --window-size=1280,800 \
  --virtual-time-budget=120000 --dump-dom \
  "http://127.0.0.1:$PORT/tests/regression.html" >"$WORK/dom.html" 2>"$WORK/chrome.err" &
CHROME_PID=$!

# --virtual-time-budget only bounds virtual time, so a real-time watchdog is
# needed to stop a hung browser.
(
  waited=0
  while [ "$waited" -lt "$TIMEOUT" ]; do
    sleep 1
    waited=$((waited + 1))
    [ -e "$WORK/done" ] && exit 0
  done
  : >"$WORK/timed-out"
  kill "$CHROME_PID" 2>/dev/null
) &
WATCHDOG=$!

wait "$CHROME_PID" 2>/dev/null
CHROME_EXIT=$?
: >"$WORK/done"

if [ -e "$WORK/timed-out" ]; then
  echo "error: Chrome did not finish within ${TIMEOUT}s (raise it with TIMEOUT=...)" >&2
  exit 3
fi

sed -n '/<pre id="out">/,/<\/pre>/p' "$WORK/dom.html" \
  | sed -e 's/<[^>]*>//g' -e 's/&lt;/</g' -e 's/&gt;/>/g' -e 's/&amp;/\&/g'

SUMMARY="$(grep -o 'DONE passes=[0-9]* failures=[0-9]*' "$WORK/dom.html" | head -1)"
if [ -z "$SUMMARY" ]; then
  echo "error: the test page never wrote a summary (Chrome exit $CHROME_EXIT). Last Chrome messages:" >&2
  tail -n 5 "$WORK/chrome.err" >&2
  exit 1
fi
echo "$SUMMARY"

PASSES="${SUMMARY#*passes=}"; PASSES="${PASSES%% *}"
FAILURES="${SUMMARY##*failures=}"
if [ "$PASSES" -eq 0 ]; then
  echo "error: no checks passed, the test list may be empty" >&2
  exit 1
fi
[ "$FAILURES" -eq 0 ]
