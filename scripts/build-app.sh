#!/bin/bash
# Builds Beacon.app from the Swift package.
#
#   scripts/build-app.sh            # release build into ./build/Beacon.app
#   scripts/build-app.sh --debug    # faster debug build
#   scripts/build-app.sh --run      # build, then launch
set -euo pipefail

cd "$(dirname "$0")/.."

CONFIG=release
RUN=0
for arg in "$@"; do
  case "$arg" in
    --debug) CONFIG=debug ;;
    --release) CONFIG=release ;;
    --run) RUN=1 ;;
    *) echo "unknown option: $arg" >&2; exit 2 ;;
  esac
done

echo "==> swift build -c $CONFIG"
swift build -c "$CONFIG"

BIN="$(swift build -c "$CONFIG" --show-bin-path)/Beacon"
APP="build/Beacon.app"

rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$BIN" "$APP/Contents/MacOS/Beacon"
cp Resources/Info.plist "$APP/Contents/Info.plist"
cp Resources/AppIcon.icns "$APP/Contents/Resources/"
# The commit is the build number, which the About panel shows in brackets after the version.
/usr/libexec/PlistBuddy -c "Set :CFBundleVersion $(git describe --always --dirty 2>/dev/null || echo unknown)" "$APP/Contents/Info.plist"

# Ad-hoc signature: enough for the app to hold a stable identity for notifications.
codesign --force --sign - --timestamp=none "$APP" >/dev/null 2>&1 || \
  echo "    (codesign failed — notifications may not be delivered)"

echo "==> built $APP"

if [ "$RUN" = "1" ]; then
  open "$APP"
fi
