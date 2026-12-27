#!/bin/zsh
# Builds the app described in app.conf.
#   ./build.sh                 build, install into /Applications and restart
#   ./build.sh --no-install    build only (folder: $BUILD_DIR, default build.noindex)
# Every build also creates the disk image in the build folder.
#
# Signing: SIGN_IDENTITY (certificate name or SHA-1) and optionally SIGN_KEYCHAIN pick the certificate, otherwise the
# app is signed ad hoc. With a fixed certificate macOS keeps the app's permissions after a rebuild, and installed
# copies can tell a real update. Locally these can be set in local.sh (not in the repository).
set -euo pipefail
cd "${0:A:h}"

# app.conf can change these
ARCHS=(arm64 x86_64)     # processors
SWIFT_FLAGS=() LINK=()   # for swiftc
SIGN_FLAGS=()            # for codesign
INTENTS=no               # yes: the app has actions for Shortcuts, Spotlight and Siri
ZIP=no                   # yes: also create a ZIP (for an updater that uses it)
OPEN=yes OPEN_ARGS=()    # start the app after installing it, and how
after_compile() { :; }   # gets the path of the app, before it is signed
after_install() { :; }
source ./app.conf
[[ -f local.sh ]] && source ./local.sh

plist() { /usr/libexec/PlistBuddy -c "Print $1" Resources/Info.plist; }
EXE=$(plist CFBundleExecutable) ID=$(plist CFBundleIdentifier) MINOS=$(plist LSMinimumSystemVersion)
B="${BUILD_DIR:-$PWD/build.noindex}"; B="${B:A}"; APP="$B/$NAME.app"
LSREGISTER=/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister
# the folder is emptied: only one that an earlier build made
if [[ -e "$B" && ! -f "$B/.build-folder" && -n "$(ls -A "$B")" ]]; then echo "BUILD_DIR holds something else: $B" >&2; exit 1; fi
rm -rf "$B"; mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"; touch "$B/.build-folder"

# Resources: everything in the folder, except the sources of the icon and Info.plist
cp Resources/Info.plist "$APP/Contents/"
for f in Resources/*(N); do
  [[ -d "$f" && -z "$(ls -A "$f")" ]] && continue
  case "${f:t}" in Info.plist|Symbol.icon|Icon) ;; *) cp -R "$f" "$APP/Contents/Resources/" ;; esac
done
# Icon with light and dark appearance (Icon Composer): compiled beforehand with scripts/icon.sh, or right here
if [[ -d Resources/Icon ]]; then cp Resources/Icon/* "$APP/Contents/Resources/"
else scripts/icon.sh "$APP/Contents/Resources"; fi

# Actions for Shortcuts are described in Metadata.appintents, made from the compiler's constant values (what Xcode
# does on its own). Whole-module, so there is a single constant-values file.
if [[ $INTENTS == yes ]]; then
  echo '["AppIntent","EntityQuery","AppEntity","TransientEntity","AppEnum","AppShortcutProviding","AppShortcutsProvider","AnyResolverProviding","AppIntentsPackage","DynamicOptionsProvider","_IntentValueRepresentable","_AssistantIntentsProvider","IntentValueQuery","ToolIntent"]' > "$B/protocols.json"
  SWIFT_FLAGS+=(-wmo -module-name "$NAME" -Xfrontend -const-gather-protocols-file -Xfrontend "$B/protocols.json")
fi
SOURCES=(Sources/**/*.swift)
for arch in $ARCHS; do
  C=(); [[ $INTENTS == yes ]] && C=(-emit-const-values-path "$B/$arch.swiftconstvalues")
  swiftc -O -target $arch-apple-macos$MINOS $SWIFT_FLAGS $C $SOURCES $LINK -o "$B/$EXE-$arch" &
done
wait
for arch in $ARCHS; do [[ -f "$B/$EXE-$arch" ]] || { echo "compiling for $arch failed" >&2; exit 1; }; done
lipo -create "$B/$EXE-"${^ARCHS} -output "$APP/Contents/MacOS/$EXE"
if [[ $INTENTS == yes ]]; then
  print -l ${SOURCES:a} > "$B/sources.txt"
  echo "$B/$ARCHS[1].swiftconstvalues" > "$B/constvalues.txt"
  xcrun appintentsmetadataprocessor --toolchain-dir "${$(xcrun --find swiftc):h:h:h}" --module-name "$NAME" \
    --sdk-root "$(xcrun --show-sdk-path)" --xcode-version "$(xcodebuild -version | awk '/Build version/ {print $3}')" \
    --platform-family macOS --deployment-target $MINOS --bundle-identifier "$ID" \
    --target-triple $ARCHS[1]-apple-macos$MINOS --binary-file "$APP/Contents/MacOS/$EXE" --output "$APP/Contents/Resources" \
    --source-file-list "$B/sources.txt" --swift-const-vals-list "$B/constvalues.txt" \
    --compile-time-extraction --deployment-aware-processing --force --quiet-warnings 2>&1 | grep -v "^20.. .*appintentsmetadataprocessor" || true
  [[ -f "$APP/Contents/Resources/Metadata.appintents/extract.actionsdata" ]] || { echo "Metadata.appintents missing" >&2; exit 1; }
fi
after_compile "$APP"

K=(); [[ -n ${SIGN_KEYCHAIN:-} ]] && K=(--keychain "$SIGN_KEYCHAIN")
codesign --force $SIGN_FLAGS -s "${SIGN_IDENTITY:--}" $K "$APP"
codesign --verify --strict "$APP"
echo "built: $APP"
[[ $ZIP == yes ]] && ditto -c -k --keepParent "$APP" "$B/$NAME.zip"

# Disk image: app, arrow to /Applications and a note about the first launch (layout in dmg/)
DMGBUILD=$(command -v dmgbuild || true)
if [[ -z $DMGBUILD ]]; then
  python3 -m venv "$B/venv" && "$B/venv/bin/pip" install -q dmgbuild==1.6.5
  DMGBUILD="$B/venv/bin/dmgbuild"
fi
"$DMGBUILD" -s dmg/settings.py -D app="$APP" "$NAME" "$B/$NAME.dmg" >/dev/null
echo "disk image: $B/$NAME.dmg"
# The build copy must not show up as a second app under "Open With", in Shortcuts or in the Services menu
$LSREGISTER -u "$APP" 2>/dev/null || true
[[ "${1:-}" == --no-install ]] && exit 0

# Replace instead of overwriting in place (macOS kills a running app whose signature turns invalid)
TO="/Applications/$NAME.app"
pkill -x "$EXE" 2>/dev/null || true
for _ in {1..50}; do pgrep -x "$EXE" >/dev/null || break; sleep 0.1; done
rm -rf "$TO"; ditto "$APP" "$TO"
$LSREGISTER -f "$TO"
after_install "$TO"
if [[ $OPEN == yes ]]; then
  # Clean environment: "open" passes on the caller's, and tools that tidy up their own processes by
  # environment variable (some terminals) would otherwise quit the app with them later
  env -i HOME="$HOME" USER="$USER" PATH=/usr/bin:/bin open -g "$TO" ${OPEN_ARGS:+--args} $OPEN_ARGS
fi
echo "installed: $TO"
