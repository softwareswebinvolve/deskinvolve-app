#!/bin/bash
# usage: verify.sh <dmg> arm64|x86_64|universal [commit]   checks without a screen what people would download
# A universal image is checked once for each chip.
# Last line: ALL OK, FAILED (exit 1), or NOT ALL CHECKED (exit 3) if a check could not be run here.
# REPO: your clone (default: the one holding this script). Give the commit the image was built from.
set -uo pipefail; H=$(cd "$(dirname "$0")" && pwd); D=$1; ARCH=$2; A=${REPO:-$(cd "$H/../../.." && pwd)}; C=${3:-$(git -C $A rev-parse HEAD)}; M=$(mktemp -d); bad=0; skipped=0; no(){ echo "FAIL $*"; bad=1; }; ok(){ echo "ok   $*"; }
case $ARCH in arm64|x86_64) ARCHS=$ARCH;; universal) ARCHS="arm64 x86_64";; *) echo "unknown architecture: $ARCH"; exit 2;; esac
hdiutil attach -quiet -nobrowse -readonly -mountpoint $M "$D" || exit 1; trap 'hdiutil detach -quiet $M' EXIT
P=$(ls -d $M/*.app); N=$(basename "$P" .app); I="$P/Contents/Info.plist"; L="$P/Contents/Frameworks/liblibrustdesk.dylib"
codesign --verify --deep --strict --all-architectures "$P" && ok "codesign: $(codesign -dv "$P" 2>&1 | grep -E 'Signature|flags' | tr '\n' ' ')" || no codesign
while IFS= read -r -d '' f; do file -b "$f" | grep -q Mach-O || continue
  for a in $ARCHS; do
    lipo "$f" -verify_arch $a 2>/dev/null || { no "arch $a missing in $f: $(lipo -archs "$f")"; continue; }
    m=$(vtool -arch $a -show-build "$f" 2>/dev/null | awk '$1 == "minos" || $1 == "version" {print $2; exit}')
    [ -n "$m" ] && [ "$(printf '%s\n12.3\n' "$m" | sort -V | tail -1)" = 12.3 ] || no "min macOS $a $m: $f"
  done
done < <(find "$P" -type f -print0); [ $bad != 0 ] || ok "architecture $ARCHS, no program needs more than macOS 12.3"
m=$(plutil -extract LSMinimumSystemVersion raw "$I" 2>/dev/null); [ "$m" = 12.3 ] && ok "Info.plist: minimum macOS 12.3" || no "Info.plist: minimum macOS is '$m', not 12.3"
for k in CFBundleName CFBundleDisplayName CFBundleIdentifier CFBundleExecutable CFBundleShortVersionString NSHumanReadableCopyright; do echo "     $k = $(plutil -extract $k raw "$I" 2>&1)"; done
echo "     URL types = $(plutil -extract CFBundleURLTypes json -o - "$I" 2>/dev/null || echo none)"
# the version, the identifier and the file name that the release tool expects, all from the commit
V=$(git -C $A show $C:src/our_update.rs | sed -n 's/^pub const RELEASE: &str = "\([0-9.]*\)";$/\1/p')
m=$(plutil -extract CFBundleShortVersionString raw "$I" 2>/dev/null); [ -n "$V" ] && [ "$m" = "$V" ] && ok "version $V" || no "version is '$m', the commit says '$V'"
m=$(plutil -extract CFBundleIdentifier raw "$I" 2>/dev/null); e=com.webinvolve.$(echo "$N" | tr '[:upper:]' '[:lower:]'); [ "$m" = $e ] && ok "identifier $e" || no "identifier is '$m', not $e"
m=$(plutil -extract NSCameraUsageDescription raw "$I" 2>/dev/null) && [ -n "$m" ] && ok "permission text, camera: $m" || no "no permission text for the camera"
e=$N-$V-${C:0:12}-$ARCH.dmg; [ "$(basename "$D")" = "$e" ] && ok "file name $e" || no "file name is $(basename "$D"), not $e"
plutil -p "$I" | grep -i rustdesk | grep -v "Based on RustDesk, copyright" && no "rustdesk in Info.plist"
bash $A/deskinvolve/check_release.sh "$P" || no check_release
# t: public half of an update key used for test builds; a released file must not hold it
# The official public keys, written here: what the shell exports must not decide what a release may hold.
s=UOiPW3uUBOUZRSGGKR1EFWdkchDFxDhauuYyZliGWlo=; u=PqxzIbLDB9h8E4JFXeYakwhI5bdjSrRWoaWzQM1WdJY=; t=L19xRvqFklvdlcOnG95q/xLwPY2R1QjOkWgAWoJta6Y=
# in each half on its own: what one half holds says nothing about the other
slice(){ half="$1"; [ "$(lipo -archs "$1" 2>/dev/null)" = $2 ] || { half=$T1; lipo "$1" -thin $2 -output "$half" 2>/dev/null; }; }
has(){ LC_ALL=C grep -aqF -- "$1" "$half"; }
T1=$(mktemp)
for a in $ARCHS; do
  slice "$L" $a || no "no $a half in $L"
  has "$s" && ok "$a server key" || no "$a server key"; has "$u" && ok "$a update key" || no "$a update key"; has "$t" && no "$a throwaway key" || ok "$a no throwaway key"
  has connect.webinvolve.com && ok "$a server" || no "$a server"
  has desk.webinvolve.com && ok "$a website" || no "$a website"
  # each of our own programs is built on its own, so an old one could have been left over
  for part in Frameworks/liblibrustdesk.dylib MacOS/service Frameworks/App.framework/App; do
    slice "$P/Contents/$part" $a && has "$C" && ok "$a source commit in $part" || no "$a source commit $C not in $part"
  done
done
rm -f "$T1"
echo "     rustdesk.com texts:"; find "$P" -type f -exec strings -a {} \; | grep -oE "[A-Za-z0-9./:_-]*rustdesk\.com[A-Za-z0-9./_-]*" | sort | uniq -c
# A path into somebody's home folder, or this computer's user. /Users/Shared is the build folder.
paths=$(find "$P" -type f -exec strings -a {} \; | grep -oE "/(Users|home)/[A-Za-z0-9._-]+/|/Users/$(id -un)" | grep -v '^/Users/Shared/' | sort | uniq -c)
[ -z "$paths" ] && ok "no personal path" || no "personal path:" $paths
for a in $ARCHS; do
  if [ $ARCH = universal ] && ! arch -$a /usr/bin/true 2>/dev/null; then echo "NOT TESTED --version $a: this computer cannot run it (Rosetta)"; skipped=1; continue; fi
  v=$(HOME=$(mktemp -d) perl -e 'alarm 30; exec @ARGV' arch -$a "$P/Contents/MacOS/$N" --version 2>&1 | tail -1); [ "$v" = 1.0.0 -o "$v" = 1.5.5 ] && ok "$a --version $v" || no "$a --version: $v"
done
echo "     size $(stat -f %z "$D") bytes"; shasum -a 256 "$D"
[ $bad = 0 ] || { echo FAILED; exit 1; }
[ $skipped = 0 ] || { echo "NOT ALL CHECKED: see NOT TESTED above"; exit 3; }
echo ALL OK
