#!/bin/zsh
# Builds Yummy.app (Apple silicon and Intel).
#   ./build.sh                 build, install into /Applications and restart
#   ./build.sh --no-install    build only (folder: $BUILD_DIR, default ~/Library/Caches/Yummy-Build)
# Every build also creates Yummy.dmg in the build folder.
#
# Signing: YUMMY_IDENTITY (certificate name or SHA-1) and optionally YUMMY_KEYCHAIN pick the certificate,
# otherwise the app is signed ad hoc. Releases are signed with the Yummy certificate, so the Screen Recording
# permission survives updates. Locally these can be set in local.sh (not in the repository).
set -euo pipefail
cd "${0:A:h}"
[[ -f local.sh ]] && source ./local.sh
NAME=Yummy
B="${BUILD_DIR:-$HOME/Library/Caches/Yummy-Build}"; APP="$B/$NAME.app"
# the folder is emptied: never one that holds anything else
case "${B:A}" in /|"$HOME"|"$HOME/Library"|"${0:A:h}"|"${PWD:A}") echo "BUILD_DIR must be a separate build folder: $B" >&2; exit 1 ;; esac
rm -rf "$B"; mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp App/Info.plist "$APP/Contents/"
cp -R App/en.lproj App/de.lproj "$APP/Contents/Resources/"
cp App/Sounds/*.caf "$APP/Contents/Resources/"
# Icon with light, dark and clear appearance (Icon Composer), compiled under the app name (actool caches icons by name)
cp -R App/Icon.icon "$B/$NAME.icon"
xcrun actool "$B/$NAME.icon" --compile "$APP/Contents/Resources" --platform macosx --minimum-deployment-target 14.0 \
  --app-icon "$NAME" --output-partial-info-plist "$B/icon.plist" >/dev/null
for arch in arm64 x86_64; do
  swiftc -O -target $arch-apple-macos14.0 App/Sources/*.swift -o "$B/yummy-$arch" &
done
wait
[[ -f "$B/yummy-arm64" && -f "$B/yummy-x86_64" ]] || { echo "compiling failed" >&2; exit 1; }
lipo -create "$B/yummy-arm64" "$B/yummy-x86_64" -output "$APP/Contents/MacOS/$NAME"
K=(); [[ -n ${YUMMY_KEYCHAIN:-} ]] && K=(--keychain "$YUMMY_KEYCHAIN")
codesign --force --options runtime -s "${YUMMY_IDENTITY:--}" $K "$APP"
codesign --verify --strict "$APP"
echo "built: $APP"

# DMG: app, arrow to /Applications and a note about the first launch (layout in dmg/)
DMGBUILD=$(command -v dmgbuild || true)
[[ -z $DMGBUILD ]] && python3 -m venv "$B/venv" >/dev/null && "$B/venv/bin/pip" install -q dmgbuild && DMGBUILD="$B/venv/bin/dmgbuild"
"$DMGBUILD" -s dmg/settings.py -D app="$APP" -D filesystem=APFS -D format=ULFO "$NAME" "$B/$NAME.dmg" >/dev/null
echo "DMG: $B/$NAME.dmg"
[[ "${1:-}" == --no-install ]] && exit 0

# Replace instead of overwriting in place (macOS kills a running app whose signature turns invalid)
pkill -x "$NAME" 2>/dev/null || true
rm -rf "/Applications/$NAME.app"; ditto "$APP" "/Applications/$NAME.app"
open -g "/Applications/$NAME.app"
echo "installed: /Applications/$NAME.app"
