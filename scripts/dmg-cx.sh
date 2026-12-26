#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
# Keep local development certificates and their contact information out of public builds.
SIGN_IDENTITY=- ./scripts/build.sh
stage="$(mktemp -d)"
trap 'rm -rf "$stage"' EXIT
for name in 'ScreenSalvage CX.app' 'Stop ScreenSalvage CX.app'; do
  ditto "dist/$name" "$stage/$name"
  codesign --verify --strict "$stage/$name"
  codesign -dv "$stage/$name" 2>&1 | grep '^Signature=adhoc' >/dev/null
done
cp Support/ReadMe.txt "$stage/Start Here.txt"
cp scripts/login-cx.sh "$stage/"
cp DeskPad-LICENSE.md "$stage/"
hdiutil create -quiet -ov -format UDZO -fs HFS+ -volname 'ScreenSalvage CX' \
  -srcfolder "$stage" 'dist/ScreenSalvage-CX.dmg'
hdiutil verify 'dist/ScreenSalvage-CX.dmg'
cd dist
shasum -a 256 ScreenSalvage-CX.dmg > SHA256SUMS
cat SHA256SUMS
