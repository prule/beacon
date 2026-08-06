#!/bin/bash
# Serves the fixtures in mocks/ over HTTP so Beacon can be exercised offline.
#
#   scripts/mock-server.sh              # serve on http://127.0.0.1:8099
#   scripts/mock-server.sh --port 9000  # serve on another port
#   BEACON_MOCK_PORT=9000 scripts/mock-server.sh
#
# Each URL path maps straight onto a file under mocks/, so
# http://127.0.0.1:8099/checkout/actuator/health is mocks/checkout/actuator/health.
# A path with no file behind it 404s — which is how scripts/mock-toggle.sh
# simulates a service being down.
#
# Runs in the foreground; Ctrl-C to stop.
set -euo pipefail

cd "$(dirname "$0")/.."

PORT="${BEACON_MOCK_PORT:-8099}"

usage() {
  sed -n '2,13p' "$0" | sed 's/^# \{0,1\}//'
}

while [ $# -gt 0 ]; do
  case "$1" in
    --port)
      [ $# -ge 2 ] || { echo "--port needs a value" >&2; exit 2; }
      PORT="$2"
      shift 2
      ;;
    --port=*) PORT="${1#--port=}"; shift ;;
    -h|--help) usage; exit 0 ;;
    *) echo "unknown option: $1" >&2; echo "try: $0 --help" >&2; exit 2 ;;
  esac
done

case "$PORT" in
  ''|*[!0-9]*) echo "port must be a number, got: $PORT" >&2; exit 2 ;;
esac

if ! command -v python3 >/dev/null 2>&1; then
  echo "python3 is required to serve the mocks but was not found." >&2
  echo "Install the command line tools with:  xcode-select --install" >&2
  exit 1
fi

if [ ! -d mocks ]; then
  echo "mocks/ not found — run this from the Beacon checkout." >&2
  exit 1
fi

echo "==> serving mocks/ on http://127.0.0.1:$PORT  (Ctrl-C to stop)"
echo
echo "    base URLs for Beacon:"
for dir in mocks/*/; do
  [ -d "$dir" ] || continue
  name="$(basename "$dir")"
  printf '      %-12s http://127.0.0.1:%s/%s\n' "$name" "$PORT" "$name"
done
echo
echo "    toggle a service down/up with:  scripts/mock-toggle.sh <service> down|up"
echo

exec python3 -m http.server "$PORT" --bind 127.0.0.1 --directory mocks
