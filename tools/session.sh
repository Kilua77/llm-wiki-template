#!/usr/bin/env bash
# Open an isolated working copy for one writing session (CHARTE.md §8):
#   cd "$(tools/session.sh <slug>)"
#   … write pages and the log entry …
#   tools/commit.sh "wiki(<bundle>): …" "<acting-agent>"
# Prints the path of a git worktree at the tip of main. Two sessions never see
# each other's unfinished files. The same slug reopens the same session.
#   tools/session.sh --list      open sessions and what they still hold
# Finished sessions (clean, published, untouched for a day) are removed on the way.
set -euo pipefail

repo="$(dirname "$(git -C "$(dirname "$(readlink -f "$0")")" rev-parse --path-format=absolute --git-common-dir)")"
# Next to the clone, not under $HOME: agent runtimes may set a $HOME of their own.
# One directory per wiki, so that two wikis can use the same slug.
root="${WIKI_SESSIONS:-$(dirname "$repo")/.cache/llm-wiki-sessions/$(basename "$repo")}"
mkdir -p "$root"

main_tip() {  # origin/main, or the main clone's own branch when there is no remote
  if git -C "$repo" remote get-url origin >/dev/null 2>&1 \
     && git -C "$repo" rev-parse -q --verify origin/main; then return; fi
  git -C "$repo" rev-parse HEAD
}

state() {  # one word: dirty | unpublished | clean
  if [ -n "$(git -C "$1" status --porcelain)" ]; then echo dirty
  elif ! git -C "$1" merge-base --is-ancestor HEAD "$tip"; then echo unpublished
  else echo clean; fi
}

if [ "${1:-}" = "--list" ]; then
  tip="$(main_tip)"
  for d in "$root"/*/; do
    [ -e "$d/.git" ] || continue
    echo "$(state "$d") $(( ( $(date +%s) - $(stat -c %Y "$d" 2>/dev/null || stat -f %m "$d") ) / 86400 ))d ${d%/}"
  done
  exit 0
fi

slug="${1:?usage: tools/session.sh <slug> | --list}"
[[ "$slug" =~ ^[a-z0-9][a-z0-9-]{0,60}$ ]] || { echo "session.sh: slug must be kebab-case" >&2; exit 2; }
if git -C "$repo" remote get-url origin >/dev/null 2>&1; then
  git -C "$repo" fetch -q origin main 2>/dev/null \
    || echo "session.sh: origin unreachable or empty, starting from the last known main" >&2
fi
tip="$(main_tip)"

for d in "$root"/*/; do
  [ -e "$d/.git" ] && [ "$(basename "$d")" != "$slug" ] || continue
  if [ "$(state "$d")" = clean ] && [ -n "$(find "$d" -maxdepth 0 -mmin +1440)" ]; then
    git -C "$repo" worktree remove "${d%/}" >&2 || true
  fi
done

dir="$root/$slug"
if [ -e "$dir/.git" ]; then
  case "$(state "$dir")" in
    clean) git -C "$dir" checkout -q --detach "$tip" ;;
    *) echo "session.sh: reopening unfinished session $slug ($(state "$dir"))" >&2 ;;
  esac
else
  git -C "$repo" worktree add -q --detach "$dir" "$tip"
fi
touch "$dir"
echo "$dir"
