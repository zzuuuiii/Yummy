#!/bin/zsh
# Builds, signs and publishes the version in Resources/Info.plist on GitHub (.github/workflows/release.yml).
#   ./release.sh notes.md    publish it with these release notes
#   ./release.sh --test      the same without publishing
set -euo pipefail
cd "${0:A:h}"
source ./app.conf
WHAT="${1:?usage: ./release.sh notes.md | --test}"
if [[ "$WHAT" == --test ]]; then ARGS=(-f publish=false)
else
  [[ -s "$WHAT" ]] || { echo "$WHAT is empty or missing" >&2; exit 1; }
  ARGS=(-f publish=true -f notes="$(<"$WHAT")")
fi
[[ -z "$(git status --porcelain)" ]] || { echo "There are uncommitted changes" >&2; exit 1; }
git fetch -q origin
[[ "$(git rev-parse HEAD)" == "$(git rev-parse origin/main)" ]] || { echo "This is not what is on main on GitHub" >&2; exit 1; }
gh workflow run release.yml -R "zzuuuiii/$NAME" --ref main $ARGS
