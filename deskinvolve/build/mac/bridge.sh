#!/bin/bash
# usage: bridge.sh <full commit>   -> the flutter_rust_bridge files of that commit, in $DESKINVOLVE_TOOLS/work
# Run it before release-commit.sh, and again whenever src/flutter_ffi.rs differs.
# Same generator command as .github/workflows/bridge.yml, with Flutter 3.44.9 and the libclang of
# Apple's Command Line Tools (LLVM_PATH: another folder that holds lib/libclang.dylib).
set -eo pipefail; H=$(cd "$(dirname "$0")" && pwd); R=${REPO:-$(cd "$H/../../.." && pwd)}; C=$1; . "$H/env.sh"; . "$H/keys.sh"; T=$DESKINVOLVE_TOOLS
[[ "$C" =~ ^[0-9a-f]{40}$ ]] || { echo "full commit needed"; exit 2; }
SRC=$T/bridge-src; W=$T/work
drop(){ git -C "$R/libs/hbb_common" worktree remove --force "$SRC/libs/hbb_common" 2>/dev/null || true; git -C "$R" worktree remove --force --force "$SRC" 2>/dev/null || true; rm -rf "${SRC:?}"; git -C "$R" worktree prune; git -C "$R/libs/hbb_common" worktree prune; }
drop; trap drop EXIT
git -C "$R" fetch -q origin
git -C "$R" worktree add -q --detach "$SRC" $C
SUB=$(git -C "$SRC" rev-parse $C:libs/hbb_common); rm -rf "${SRC:?}/libs/hbb_common"
git -C "$R/libs/hbb_common" cat-file -e $SUB 2>/dev/null || git -C "$R/libs/hbb_common" fetch -q origin
git -C "$R/libs/hbb_common" worktree add -q --detach "$SRC/libs/hbb_common" $SUB
A="$SRC" WORK="$W" bash "$H/sync-from.sh"
# the Rust build scripts, which the generator runs, refuse to work without a flavour; either one will do
export DESKINVOLVE_FLAVOUR=support DEVELOPER_DIR=${DEVELOPER_DIR:-/Applications/Xcode.app/Contents/Developer} MACOSX_DEPLOYMENT_TARGET=12.3
cd "$W"; rm -f src/bridge_generated*.rs flutter/lib/generated_bridge.dart flutter/lib/generated_bridge.freezed.dart flutter/macos/Runner/bridge_generated.h
(cd flutter; flutter config --no-enable-swift-package-manager >/dev/null; flutter pub get --enforce-lockfile)
flutter_rust_bridge_codegen --llvm-path "${LLVM_PATH:-/Library/Developer/CommandLineTools/usr}" --rust-input ./src/flutter_ffi.rs --dart-output ./flutter/lib/generated_bridge.dart --c-output ./flutter/macos/Runner/bridge_generated.h
for f in src/bridge_generated.rs src/bridge_generated.io.rs flutter/lib/generated_bridge.dart flutter/lib/generated_bridge.freezed.dart flutter/macos/Runner/bridge_generated.h; do [ -s "$f" ] || { echo "$f was not made"; exit 1; }; done
echo "bridge files are in $W"
