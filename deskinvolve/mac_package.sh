#!/bin/bash
# Turns a built release app into a disk image: licence, free ad-hoc signature, checks.
#   deskinvolve/mac_package.sh <built .app> <output folder>
# The image is named <app>-<version>-<first 12 characters of the commit>-<arm64 or x86_64>.dmg, so
# an old file cannot be taken for a new one. The version is RELEASE in src/our_update.rs.
# An ad-hoc signature needs no Apple account. macOS therefore warns when the app is first opened.
set -euo pipefail
[ $# = 2 ] || { echo "usage: $0 <built .app> <output folder>"; exit 2; }
root=$(cd "$(dirname "$0")/.." && pwd)
built=$1
name=$(basename "$built" .app)
version=$(sed -n 's/^pub const RELEASE: &str = "\([0-9]*\.[0-9]*\.[0-9]*\)";$/\1/p' "$root/src/our_update.rs")
[ -n "$version" ] || { echo "no version in src/our_update.rs"; exit 1; }
[ "$(plutil -extract CFBundleShortVersionString raw "$built/Contents/Info.plist")" = "$version" ] ||
  { echo "the app was not built as version $version"; exit 1; }
[ -z "$(git -C "$root" status --porcelain)" ] || { echo "commit first: the name carries the commit"; exit 1; }
commit=$(git -C "$root" rev-parse HEAD)
grep -aqF -- "$commit" "$built/Contents/Frameworks/liblibrustdesk.dylib" ||
  { echo "the app was not built from $commit"; exit 1; }
arch=$(lipo -archs "$built/Contents/MacOS/$name")
case "$arch" in arm64|x86_64) ;; *) echo "unexpected architecture: $arch"; exit 1 ;; esac
image="$2/$name-$version-${commit:0:12}-$arch.dmg"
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
