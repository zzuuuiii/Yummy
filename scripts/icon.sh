#!/bin/zsh
# Compiles Resources/Symbol.icon (Icon Composer, light and dark appearance). Needs macOS 26 and Xcode 26 or later.
#   scripts/icon.sh            into Resources/Icon, to check it in (for apps that are built on an older macOS)
#   scripts/icon.sh <folder>   somewhere else (build.sh does that when there is no Resources/Icon)
set -euo pipefail
cd "${0:A:h}/.."
source ./app.conf
OUT="${1:-Resources/Icon}"; mkdir -p "$OUT"
T=$(mktemp -d); trap 'rm -rf "$T"' EXIT
# Compiled under the app name: actool caches icons by name, otherwise another app's icon can end up in the bundle
cp -R Resources/Symbol.icon "$T/$NAME.icon"; mkdir "$T/out"
xcrun actool "$T/$NAME.icon" --compile "$T/out" --platform macosx --app-icon "$NAME" \
  --minimum-deployment-target "$(/usr/libexec/PlistBuddy -c "Print LSMinimumSystemVersion" Resources/Info.plist)" \
  --output-partial-info-plist "$T/icon.plist" >/dev/null
[[ -s "$T/out/Assets.car" && -s "$T/out/$NAME.icns" ]] || { echo "actool made no icon" >&2; exit 1; }
cp "$T/out/Assets.car" "$T/out/$NAME.icns" "$OUT/"
