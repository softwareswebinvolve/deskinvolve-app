#!/bin/bash
# Turns a built release app into a disk image: licence, free ad-hoc signature, checks.
#   deskinvolve/mac_package.sh <built .app> <output .dmg>
# An ad-hoc signature needs no Apple account. macOS therefore warns when the app is first opened.
set -euo pipefail
[ $# = 2 ] || { echo "usage: $0 <built .app> <output .dmg>"; exit 2; }
root=$(cd "$(dirname "$0")/.." && pwd)
built=$1 image=$2
name=$(basename "$built" .app)
stage=$(mktemp -d)
mount="$stage/mounted"
cleanup() {
  [ ! -d "$mount" ] || hdiutil detach -quiet "$mount" || true
  rm -rf "$stage"
}
trap cleanup EXIT

mkdir "$stage/image"
app="$stage/image/$name.app"
ditto "$built" "$app"
cp "$root/LICENCE" "$root/deskinvolve/NOTICE.txt" "$app/Contents/Resources/"
ln -s /Applications "$stage/image/Applications"

# Debug notes name the folders of the computer that built the app. Nothing at run time needs them.
while IFS= read -r -d '' file; do
  if file -b "$file" | grep -q 'Mach-O'; then strip -S "$file"; fi
done < <(find "$app/Contents" -type f -print0)

# Ad-hoc signatures have no team, so library validation would refuse the app's own frameworks.
# The rest of the hardened runtime stays on.
entitlements="$stage/entitlements.plist"
cp "$root/flutter/macos/Runner/Release.entitlements" "$entitlements"
plutil -insert 'com\.apple\.security\.cs\.disable-library-validation' -bool true "$entitlements"
bash "$root/.github/scripts/sign-macos-app.sh" "$app" - "$entitlements"
bash "$root/deskinvolve/check_release.sh" "$app"

mkdir -p "$(dirname "$image")"
rm -f "$image"
hdiutil create -quiet -volname "$name" -srcfolder "$stage/image" -format UDZO -fs HFS+ "$image"

# What people really get.
mkdir "$mount"
hdiutil attach -quiet -nobrowse -readonly -mountpoint "$mount" "$image"
codesign --verify --deep --strict "$mount/$name.app"
for file in LICENCE NOTICE.txt; do test -s "$mount/$name.app/Contents/Resources/$file"; done
echo "architecture: $(lipo -archs "$mount/$name.app/Contents/MacOS/$name")"
shasum -a 256 "$image"
