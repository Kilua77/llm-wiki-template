#!/usr/bin/env bash
# Standard write path for every agent (CHARTE.md §8):
#   tools/commit.sh "wiki(<bundle>): <action> — <object>" "<acting-agent>"
# Works from a session worktree (tools/session.sh, the normal case) or from the
# main clone. Under a lock: commit, rebase on main, regenerate the indexes, lint
# the result, push. Everything in the current tree is committed. Without a remote,
# the commit lands on the main clone's branch instead of being pushed.
#
# When it refuses (lint, or the same lines changed elsewhere), the commit is undone
# and the files stay as they are: fix them and run the same command again.
set -euo pipefail

here="$(dirname "$(readlink -f "$0")")"
# The main clone, also when this copy of the script lives in a session worktree.
main_clone="$(dirname "$(git -C "$here" rev-parse --path-format=absolute --git-common-dir)")"

# Re-invoke under the lock in command mode with close-on-exec (-o): the lock
# fd lives only in the flock parent process — never in this script or its
# children. Anything forked below (notably git's credential-cache--daemon,
# which outlives the script) cannot inherit the descriptor and hold the lock
# forever. (Paid-for lesson: a daemon forked under a file lock inherits it.)
#
# The lock is named after the MAIN CLONE: several wikis on one machine do not
# block each other, and all the sessions of one wiki share a single lock. Named
# after the current directory, every session worktree would get a lock of its own.
if [ -z "${WIKI_COMMIT_LOCKED:-}" ]; then
  exec flock -o "${WIKI_LOCK:-/tmp/llm-wiki.$(basename "$main_clone")}" \
    env WIKI_COMMIT_LOCKED=1 bash "$here/commit.sh" "$@"
fi

cd "$(git -C "$here" rev-parse --show-toplevel)"

msg="${1:?usage: tools/commit.sh \"message\" \"acting-agent\"}"
agent="${2:?acting-agent required, e.g. <agent>/<model>}"

# Preflight — fail fast with a clear message instead of a mid-commit traceback.
# Agent runtimes often put their own python3 first on PATH, without PyYAML.
PY=""
for candidate in python3 /usr/bin/python3; do
  if "$candidate" -c "import yaml" 2>/dev/null; then PY="$candidate"; break; fi
done
[ -n "$PY" ] || {
  echo "commit.sh: PyYAML missing — run: pip3 install --user -r tools/requirements.txt" >&2
  exit 1
}

in_session=0; [ "$main_clone" = "$PWD" ] || in_session=1
has_remote=0
if url="$(git remote get-url origin 2>/dev/null)"; then
  has_remote=1
  . tools/lib/template-origin.sh
  if is_template_remote "$url"; then
    echo "commit.sh: refused, origin is the template itself ($url)." >&2
    echo "Run tools/init.sh first, or point origin at your own repository." >&2
    exit 1
  fi
  branch="$(git symbolic-ref -q --short HEAD || true)"
  if [ -n "$branch" ] && [ "$branch" != main ]; then
    echo "commit.sh: refused, this clone is on branch '$branch' and commit.sh publishes main." >&2
    exit 1
  fi
fi

git add -A
made=1
if git diff --cached --quiet; then
  # Nothing new: only worth going on to push a commit left behind while offline.
  if [ "$has_remote" = 0 ] || ! git rev-parse -q --verify origin/main >/dev/null \
     || git merge-base --is-ancestor HEAD origin/main; then
    echo "commit.sh: nothing to commit in $PWD" >&2
    exit 1
  fi
  made=0
else
  # --no-verify: the pre-commit hook would lint a tree that is about to change;
  # the lint below runs on what is really published.
  git commit -q --no-verify -m "$msg" -m "Acting-Agent: $agent"
fi

undo() {  # take the commit back, keep the files
  [ "$made" = 1 ] || return 0
  if git rev-parse -q --verify HEAD~1 >/dev/null; then git reset -q HEAD~1; else git update-ref -d HEAD; fi
}

offline=0
for attempt in 1 2 3; do
  base=""
  if [ "$has_remote" = 1 ]; then
    if git fetch -q origin main 2>/dev/null; then base=origin/main
    elif ! git ls-remote -q origin >/dev/null 2>&1; then offline=1; fi   # else: an empty repository
  elif [ "$in_session" = 1 ]; then
    base="$(git -C "$main_clone" rev-parse HEAD)"
  fi
  # log.md and index.md merge as unions (.gitattributes), so parallel sessions
  # in one bundle only conflict when they edit the same lines of a page.
  if [ -n "$base" ] && ! git rebase -q "$base" >/dev/null 2>&1; then
    echo "commit.sh: another session changed the same lines:" >&2
    git diff --name-only --diff-filter=U | sed 's/^/  /' >&2
    git rebase --abort
    undo
    echo "Nothing was published; your files are intact. Compare with: git diff HEAD...$base" >&2
    exit 1
  fi
  # A union merge of two entries written the same day repeats the day heading.
  git show --format= --name-only HEAD -- 'bundles/*/log.md' | while read -r f; do
    [ -f "$f" ] || continue
    awk '/^$/ { blank++; next }
         /^## / && $0 == day { blank = 0; next }
         { while (blank > 0) { print ""; blank-- } }
         /^## / { day = $0 }
         { print }' "$f" > "$f.tmp"
    if cmp -s "$f" "$f.tmp"; then rm "$f.tmp"; else mv "$f.tmp" "$f"; fi
  done
  "$PY" tools/gen-index.py >/dev/null
  if ! "$PY" tools/lint.py; then
    undo
    echo "commit.sh: lint refused, nothing was published. Fix the errors above, then run again." >&2
    exit 1
  fi
  git add -A
  git diff --cached --quiet || git commit -q --amend --no-edit --no-verify

  if [ "$has_remote" = 0 ]; then
    if [ "$in_session" = 1 ] && ! git -C "$main_clone" merge -q --ff-only "$(git rev-parse HEAD)" 2>/dev/null; then
      undo
      echo "commit.sh: $main_clone has uncommitted changes to the same files. Commit them there," >&2
      echo "then run again. Nothing was published; your files are intact." >&2
      exit 1
    fi
    done_as="no remote configured, committed locally only:"
    break
  fi
  if [ "$offline" = 1 ]; then
    echo "commit.sh: origin is unreachable. The commit is kept locally; run the same command again to push it." >&2
    exit 1
  fi
  if git push -q origin HEAD:main; then done_as="pushed"; break; fi
  if [ "$attempt" = 3 ]; then
    echo "commit.sh: push failed three times. The commit is kept locally; run the same command again to push it." >&2
    exit 1
  fi
done

echo "commit.sh: $done_as $(git rev-parse --short HEAD) with:"
git show --format= --name-status HEAD | sed '/\/index\.md$/d; s/^/  /' \
  | awk 'NR <= 25; END { if (NR > 25) print "  … and " NR - 25 " more" }'

# From a session, bring the main clone up to date: it is what readers search.
if [ "$in_session" = 1 ] && [ "$has_remote" = 1 ]; then
  if [ "$(git -C "$main_clone" symbolic-ref -q --short HEAD)" != main ] \
     || ! git -C "$main_clone" merge -q --ff-only origin/main 2>/dev/null; then
    echo "commit.sh: note — $main_clone has local changes and stays behind until they are committed"
  fi
fi

# New pages: name the close pages of other bundles while the work is fresh.
# A reminder only, it never fails the commit (CHARTE §7.1).
if [ "$(find bundles -mindepth 1 -maxdepth 1 -type d | wc -l)" -gt 1 ]; then
  mapfile -t created < <(git show --format= --name-only --diff-filter=A HEAD -- 'bundles/*/*/*.md' \
    | grep -vE '/(raw|references)/|/index\.md$' | head -5)
  [ "${#created[@]}" = 0 ] || "$PY" tools/search.py --near -n 3 "${created[@]}" || true
fi
