#!/bin/zsh
# Makes the disk image next to a signed app: app, arrow to /Applications and a note about the first launch (layout in dmg/).
#   scripts/dmg.sh <Name.app>
set -euo pipefail
APP="${1:A}"
cd "${0:A:h}/.."
source ./app.conf
DMGBUILD=$(command -v dmgbuild || true)
if [[ -z $DMGBUILD ]]; then
  T=$(mktemp -d); trap 'rm -rf "$T"' EXIT
  python3 -m venv "$T/venv" && "$T/venv/bin/pip" install -q dmgbuild==1.6.5
  DMGBUILD="$T/venv/bin/dmgbuild"
fi
"$DMGBUILD" -s dmg/settings.py -D app="$APP" "$NAME" "${APP:h}/$NAME.dmg" >/dev/null
