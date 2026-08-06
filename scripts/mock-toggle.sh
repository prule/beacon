#!/bin/bash
# Simulates a mock service going up or down for scripts/mock-server.sh.
#
#   scripts/mock-toggle.sh checkout down    # rename its fixtures away → endpoints 404
#   scripts/mock-toggle.sh checkout up      # put them back
#   scripts/mock-toggle.sh checkout status  # report without changing anything
#   scripts/mock-toggle.sh --all status     # every mock service
#
# "down" renames each file under mocks/<service>/ to <file>.disabled, so the
# server has nothing to serve and answers 404. Beacon reads that as DOWN. No
# server restart is needed — files are resolved per request.
set -euo pipefail

cd "$(dirname "$0")/.."

usage() {
  sed -n '2,12p' "$0" | sed 's/^# \{0,1\}//'
}

services() {
  for dir in mocks/*/; do
    [ -d "$dir" ] || continue
    basename "$dir"
  done
}

if [ $# -eq 1 ] && { [ "$1" = "-h" ] || [ "$1" = "--help" ]; }; then
  usage
  exit 0
fi

if [ $# -ne 2 ]; then
  echo "usage: $0 <service|--all> <down|up|status>" >&2
  echo "services: $(services | tr '\n' ' ')" >&2
  exit 2
fi

TARGET="$1"
ACTION="$2"

case "$ACTION" in
  down|up|status) ;;
  *) echo "unknown action: $ACTION (expected down, up or status)" >&2; exit 2 ;;
esac

if [ ! -d mocks ]; then
  echo "mocks/ not found — run this from the Beacon checkout." >&2
  exit 1
fi

if [ "$TARGET" = "--all" ] || [ "$TARGET" = "all" ]; then
  TARGETS="$(services)"
  [ -n "$TARGETS" ] || { echo "no mock services found under mocks/" >&2; exit 1; }
else
  if [ ! -d "mocks/$TARGET" ]; then
    echo "unknown service: $TARGET" >&2
    echo "known services: $(services | tr '\n' ' ')" >&2
    exit 1
  fi
  TARGETS="$TARGET"
fi

# Counts fixture files for a service: enabled (servable) and disabled.
count() { # count <service> <enabled|disabled>
  if [ "$2" = "disabled" ]; then
    find "mocks/$1" -type f -name '*.disabled' | wc -l | tr -d ' '
  else
    find "mocks/$1" -type f ! -name '*.disabled' | wc -l | tr -d ' '
  fi
}

report() {
  local service="$1"
  local enabled disabled state
  enabled="$(count "$service" enabled)"
  disabled="$(count "$service" disabled)"
  if [ "$enabled" -eq 0 ] && [ "$disabled" -gt 0 ]; then
    state="down"
  elif [ "$disabled" -eq 0 ]; then
    state="up"
  else
    state="partial"
  fi
  printf '%-12s %-8s (%s served, %s disabled)\n' "$service" "$state" "$enabled" "$disabled"
}

for service in $TARGETS; do
  case "$ACTION" in
    down)
      while IFS= read -r file; do
        [ -n "$file" ] || continue
        mv "$file" "$file.disabled"
      done < <(find "mocks/$service" -type f ! -name '*.disabled')
      ;;
    up)
      while IFS= read -r file; do
        [ -n "$file" ] || continue
        mv "$file" "${file%.disabled}"
      done < <(find "mocks/$service" -type f -name '*.disabled')
      ;;
    status) ;;
  esac
  report "$service"
done
