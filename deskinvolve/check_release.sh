#!/bin/bash
# Checks built release files: deskinvolve/check_release.sh <file or .app> ...
# Fails if something that only tests may contain, or upstream's servers, is inside.
set -euo pipefail
[ $# -gt 0 ] || { echo "usage: $0 <file or .app> ..."; exit 2; }
bad=0
for target in "$@"; do
  [ -e "$target" ] || { echo "missing: $target"; exit 2; }
  while IFS= read -r -d '' file; do
    for text in \
      DESKINVOLVE_LOCAL_WEBSITE_PORT \
      DESKINVOLVE-DUMMY \
      OeVuKk5nlHiXp+APNn0Y3pC1Iwpwn44JGqrQCsWqmBw= \
      api.rustdesk.com admin.rustdesk.com rs-ny.rustdesk.com; do
      if LC_ALL=C grep -aqF -- "$text" "$file"; then echo "FOUND $text in $file"; bad=1; fi
    done
  done < <(find "$target" -type f -print0)
done
[ $bad = 0 ] && echo "release files are clean"
exit $bad
