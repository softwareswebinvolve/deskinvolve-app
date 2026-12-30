# source this file. What the build scripts may delete or overwrite, and the disk they need.
MARK=.deskinvolve-owned

# A build stops before a compile step when less than 6 GB is free, and before any other step when
# less than 4 GB is. No step is known to need more than about 2.5 GB. room [GB], step <name> [GB]
free(){ df -g ~ | tail -1 | awk '{print $4}'; }
room(){ local need=${1:-4} have; have=$(free); [ "$have" -ge $need ] || { echo "disk below $need GB ($have GB free). Safe to delete: $DESKINVOLVE_TOOLS/target-release, the release compile folder (deleting it only costs compile time)."; exit 1; }; }
step(){ room $2; echo "== $(date +%H:%M:%S) $1 ($(free) GB free)"; }

refuse(){ echo "refused to delete or overwrite '$1': $2. Delete it yourself if it is an old build folder, or choose another." >&2; return 1; }

# may_overwrite <folder> [repository]: true only for a folder that is missing, empty, marked by these
# scripts, or a worktree of that repository which these scripts made (marked in its git folder, so
# that the sources stay clean).
may_overwrite(){
  local d=$1 repo=${2:-} real home g common
  while [[ $d == ?*/ ]]; do d=${d%/}; done
  [[ $d == /* ]] || { refuse "$d" "not a full path"; return; }
  [ "$d" != / ] || { refuse "$d" "it is the whole disk"; return; }
  case "$d/" in *//*|*/./*|*/../*) refuse "$d" "write the path without //, . or .."; return;; esac
  [ ! -L "$d" ] || { refuse "$d" "it is a symbolic link"; return; }
  [ -e "$d" ] || return 0
  [ -d "$d" ] || { refuse "$d" "it is not a folder"; return; }
  real=$(cd -P "$d" && pwd -P) && home=$(cd -P "$HOME" && pwd -P) || { refuse "$d" "it cannot be opened"; return; }
  [ "$real" != / ] && [[ "$home/" != "$real/"* ]] || { refuse "$d" "it is or holds the home folder"; return; }
  if [ -f "$d/.git" ]; then
    g=$(git -C "$d" rev-parse --absolute-git-dir 2>/dev/null) && [ -n "$repo" ] &&
      common=$(cd "$repo" && cd "$(git rev-parse --git-common-dir)" && pwd -P) &&
      [[ "$(cd -P "$g" && pwd -P)" == "$common"/worktrees/* ]] && [ -f "$g/deskinvolve-owned" ] &&
      [ "$(cd -P "$(dirname "$(cat "$g/gitdir")")" && pwd -P)" = "$real" ] ||
      { refuse "$d" "it is a git checkout that these scripts did not make"; return; }
    return 0
  fi
  [ -z "$(ls -A "$d")" ] && return 0
  [ -f "$d/$MARK" ] && [ ! -L "$d/$MARK" ] || { refuse "$d" "it holds files and no marker of these scripts"; return; }
}

# right after `git worktree add`
own_worktree(){ echo "made by the DeskInvolve build scripts" > "$(git -C "$1" rev-parse --absolute-git-dir)/deskinvolve-owned"; }

# drop_worktree <repository> <folder>: our worktree of the repository, with its submodule's
drop_worktree(){
  local r=$1 d=$2
  may_overwrite "$d" "$r" || return 1
  if [ -e "$d/libs/hbb_common" ]; then git -C "$r/libs/hbb_common" worktree remove --force "$d/libs/hbb_common" 2>/dev/null || true; fi
  git -C "$r" worktree remove --force --force "$d" 2>/dev/null || true
  rm -rf "${d:?}"
  git -C "$r" worktree prune; git -C "$r/libs/hbb_common" worktree prune
}
