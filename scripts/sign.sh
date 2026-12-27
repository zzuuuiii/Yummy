#!/bin/zsh
# Signs a built app. Called by build.sh, and on GitHub in a step of its own that is the only one with the key.
#   scripts/sign.sh <Name.app>
# SIGN_IDENTITY (certificate name or SHA-1) and optionally SIGN_KEYCHAIN pick the certificate, otherwise the app is
# signed ad hoc. With a fixed certificate macOS keeps the app's permissions after an update, and installed copies can
# tell a real update. Locally these can be set in local.sh (not in the repository).
set -euo pipefail
APP="${1:A}"
cd "${0:A:h}/.."
SIGN_FLAGS=()          # for codesign
ZIP=no                 # yes: also create a ZIP (for an updater that uses it)
UPDATE_SIGNATURE=no    # yes: also sign the ZIP with the update key (scripts/update-key.swift)
source ./app.conf
[[ -f local.sh ]] && source ./local.sh
K=(); [[ -n ${SIGN_KEYCHAIN:-} ]] && K=(--keychain "$SIGN_KEYCHAIN")
codesign --force $SIGN_FLAGS -s "${SIGN_IDENTITY:--}" $K "$APP"
codesign --verify --strict "$APP"
if [[ $ZIP == yes ]]; then
  ditto -c -k --keepParent "$APP" "${APP:h}/$NAME.zip"
  # the key is only there for a release
  if [[ $UPDATE_SIGNATURE == yes && -n ${UPDATE_KEY:-} ]]; then
    swift scripts/update-key.swift sign "${APP:h}/$NAME.zip" > "${APP:h}/$NAME.zip.sig"
  fi
fi
