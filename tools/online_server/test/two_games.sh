#!/usr/bin/env bash
# Two real copies of HUMANMON play together: the host on "home wifi" (straight to the server),
# the guest behind a pretend college network that blocks WebSockets.
#   GODOT=/path/to/godot bash tools/online_server/test/two_games.sh [--window]
# --window runs them in windows (under xvfb-run if there is no screen) and saves a picture from each.
set -euo pipefail
HERE="$(cd "$(dirname "$0")" && pwd)"
PROJECT="$(cd "$HERE/../../.." && pwd)"
GODOT="${GODOT:-godot}"
WORK="$(mktemp -d)"
PORT=18100
STRICT=18101
HEADLESS="--headless"
WRAP=""
if [ "${1:-}" = "--window" ]; then
  HEADLESS=""
  if [ -z "${DISPLAY:-}" ]; then WRAP="xvfb-run -a -s -screen\ 0\ 1280x720x24"; fi
fi
node -e "require('$HERE/../server.js').createServer().listen($PORT,'127.0.0.1')" &
SERVER=$!
node "$HERE/strict_network.js" $STRICT $PORT --no-upgrade &
PROXY=$!
trap 'kill $SERVER $PROXY 2>/dev/null || true; rm -rf "$WORK"' EXIT
sleep 1
run() { # role server shot
  if [ -n "$WRAP" ]; then
    xvfb-run -a -s "-screen 0 1280x720x24" "$GODOT" --path "$PROJECT" --rendering-driver opengl3 -s res://tests/online_two_games.gd -- --role="$1" --server="$2" --dir="$WORK" --shot="$3"
  else
    "$GODOT" $HEADLESS --path "$PROJECT" -s res://tests/online_two_games.gd -- --role="$1" --server="$2" --dir="$WORK" ${3:+--shot="$3"}
  fi
}
SHOT_DIR="${SHOT_DIR:-/tmp}"
if [ -n "$HEADLESS" ]; then H_SHOT=""; G_SHOT=""; else H_SHOT="$SHOT_DIR/online_host.png"; G_SHOT="$SHOT_DIR/online_guest.png"; fi
run host "http://127.0.0.1:$PORT" "$H_SHOT" > "$WORK/host.log" 2>&1 &
HOST=$!
run guest "http://127.0.0.1:$STRICT" "$G_SHOT" > "$WORK/guest.log" 2>&1 &
GUEST=$!
set +e
wait $HOST; H=$?
wait $GUEST; G=$?
set -e
grep -h -E "^\[(host|guest)\]" "$WORK/host.log" "$WORK/guest.log" || true
grep -h -E "FAIL" "$WORK/host.log" "$WORK/guest.log" || true
if [ $H -ne 0 ] || [ $G -ne 0 ]; then echo "TWO GAMES: failed (host $H, guest $G)"; exit 1; fi
echo "TWO GAMES: both passed"
