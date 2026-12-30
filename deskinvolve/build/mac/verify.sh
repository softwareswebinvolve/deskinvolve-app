#!/bin/bash
# usage: verify.sh <dmg> <arch> [commit]   checks without a screen what people would download
# REPO: your clone (default: the one holding this script). Give the commit the image was built from.
set -uo pipefail; H=$(cd "$(dirname "$0")" && pwd); . "$H/keys.sh"; D=$1; ARCH=$2; A=${REPO:-$(cd "$H/../../.." && pwd)}; C=${3:-$(git -C $A rev-parse HEAD)}; M=$(mktemp -d); bad=0; no(){ echo "FAIL $*"; bad=1; }; ok(){ echo "ok   $*"; }
hdiutil attach -quiet -nobrowse -readonly -mountpoint $M "$D" || exit 1; trap 'hdiutil detach -quiet $M' EXIT
P=$(ls -d $M/*.app); N=$(basename "$P" .app); I="$P/Contents/Info.plist"; L="$P/Contents/Frameworks/liblibrustdesk.dylib"
codesign --verify --deep --strict "$P" && ok "codesign: $(codesign -dv "$P" 2>&1 | grep -E 'Signature|flags' | tr '\n' ' ')" || no codesign
while IFS= read -r -d '' f; do file -b "$f" | grep -q Mach-O || continue
  lipo -archs "$f" | grep -qw $ARCH || no "arch $f: $(lipo -archs "$f")"
  m=$(vtool -arch $ARCH -show-build "$f" 2>/dev/null | awk '/minos|version/ {print $2; exit}'); [ "$(printf '%s\n12.3\n' "$m" | sort -V | tail -1)" = 12.3 ] || no "min macOS $m: $f"
done < <(find "$P" -type f -print0); ok "architecture $ARCH, nothing needs more than macOS 12.3 (Info.plist: $(plutil -extract LSMinimumSystemVersion raw "$I"))"
for k in CFBundleName CFBundleDisplayName CFBundleIdentifier CFBundleExecutable CFBundleShortVersionString NSHumanReadableCopyright; do echo "     $k = $(plutil -extract $k raw "$I" 2>&1)"; done
echo "     URL types = $(plutil -extract CFBundleURLTypes json -o - "$I" 2>/dev/null || echo none)"
plutil -p "$I" | grep -i rustdesk | grep -v "Based on RustDesk, copyright" && no "rustdesk in Info.plist"
bash $A/deskinvolve/check_release.sh "$P" || no check_release
# t: public half of an update key used for test builds; a released file must not hold it
s=$DESKINVOLVE_SERVER_KEY; u=$DESKINVOLVE_UPDATE_KEY; t=L19xRvqFklvdlcOnG95q/xLwPY2R1QjOkWgAWoJta6Y=
has(){ LC_ALL=C grep -aqF -- "$1" "$L"; }
has "$s" && ok "server key" || no "server key"; has "$u" && ok "update key" || no "update key"; has "$t" && no "throwaway key" || ok "no throwaway key"
has connect.webinvolve.com && ok server || no server; has "$C" && ok "source commit $C" || no "source commit"
echo "     rustdesk.com texts:"; find "$P" -type f -exec strings -a {} \; | grep -oE "[A-Za-z0-9./:_-]*rustdesk\.com[A-Za-z0-9./_-]*" | sort | uniq -c
echo "     private paths:"; find "$P" -type f -exec strings -a {} \; | grep -oE "/Users/[a-z]+" | sort | uniq -c
v=$(HOME=$(mktemp -d) perl -e 'alarm 15; exec @ARGV' "$P/Contents/MacOS/$N" --version 2>&1 | tail -1); [ "$v" = 1.0.0 -o "$v" = 1.5.5 ] && ok "--version $v" || no "--version: $v"
shasum -a 256 "$D"; [ $bad = 0 ] && echo ALL OK; exit $bad
