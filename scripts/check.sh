#!/bin/zsh
# Checks what build.sh made: signature, processors, icon and the disk image.
#   scripts/check.sh             after ./build.sh --no-install
#   scripts/check.sh --release   signed with the keys that installed copies expect
set -euo pipefail
cd "${0:A:h}/.."
ARCHS=(arm64 x86_64) CERTIFICATE="" UPDATE_SIGNATURE=no
source ./app.conf
[[ -f local.sh ]] && source ./local.sh
B="${BUILD_DIR:-$PWD/build.noindex}"
fail() { echo "check failed: $1" >&2; exit 1; }
plist() { /usr/libexec/PlistBuddy -c "Print $2" "$1/Contents/Info.plist" 2>/dev/null; }
check() {
  codesign --verify --deep --strict "$1" || fail "signature of $1"
  if [[ "${2:-}" == --release && -n $CERTIFICATE ]]; then
    codesign -d -r- "$1" 2>&1 | grep -qi "certificate leaf = H\"$CERTIFICATE\"" || fail "$1 is not signed with the certificate"
  fi
  local exe="$1/Contents/MacOS/$(plist "$1" CFBundleExecutable)" a
  for a in $ARCHS; do lipo -archs "$exe" | grep -qw $a || fail "$a missing in $exe"; done
  [[ "$(plist "$1" CFBundleIconName)" == "$NAME" && -s "$1/Contents/Resources/$NAME.icns" && -s "$1/Contents/Resources/Assets.car" ]] || fail "icon of $1"
}
check "$B/$NAME.app" "${1:-}"
M=$(mktemp -d)
hdiutil attach "$B/$NAME.dmg" -nobrowse -readonly -noautoopen -mountpoint "$M" >/dev/null 2>&1 || fail "the disk image doesn't open"
trap 'hdiutil detach "$M" -force >/dev/null 2>&1; rmdir "$M" 2>/dev/null || true' EXIT
[[ "$(readlink "$M/Applications")" == /Applications ]] || fail "no Applications folder in the disk image"
[[ -s "$M/.DS_Store" && -s "$M/.background.tiff" ]] || fail "the disk image has no layout"
check "$M/$NAME.app" "${1:-}"
[[ "$(plist "$M/$NAME.app" CFBundleShortVersionString)" == "$(plist "$B/$NAME.app" CFBundleShortVersionString)" ]] || fail "another version in the disk image"
if [[ "${1:-}" == --release && $UPDATE_SIGNATURE == yes ]]; then
  swift scripts/update-key.swift verify "$B/$NAME.zip" "$B/$NAME.zip.sig" || fail "signature of the update"
fi
echo "ok: $NAME $(plist "$B/$NAME.app" CFBundleShortVersionString)"
