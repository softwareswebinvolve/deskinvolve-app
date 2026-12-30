#!/bin/bash
# copies the app into a work folder and applies upstream's Flutter 3.44 patches there
# usage: A=<source checkout> WORK=<work folder> sync-from.sh   (the work folder is overwritten)
set -e; H=$(cd "$(dirname "$0")" && pwd); W=${WORK:?set WORK}; A=${A:?set A}; . "$H/guard.sh"
may_overwrite "$W"; mkdir -p "$W"; echo "made by the DeskInvolve build scripts" > "$W/$MARK"
[ -d "$W/.git" ] || git init -q "$W"
rsync -a --delete --exclude .git --exclude /target --exclude .dart_tool --exclude build --exclude 'generated_bridge*' --exclude 'bridge_generated*' --exclude ephemeral --exclude .flutter-plugins\* --exclude test/failures --exclude "/$MARK" "$A/" "$W/"
cd "$W"; git add -A >/dev/null; git -c user.name=x -c user.email=x@localhost commit -qm base --allow-empty
PATH="$H/shims:$PATH" bash .github/patches/apply_flutter_3.44_source_patches.sh >/dev/null
