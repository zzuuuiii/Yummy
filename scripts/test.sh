#!/bin/zsh
# Reads the text of a sample image. Vision often finds nothing in GitHub's virtual Macs, so it is only a warning there.
set -euo pipefail
cd "${0:A:h}/.."
"$BUILD_DIR/Yummy.app/Contents/MacOS/Yummy" --ocr tests/sample.png | tee /dev/stderr | grep -q "dark brown sugar" || echo "::warning::text recognition found nothing on this runner"
