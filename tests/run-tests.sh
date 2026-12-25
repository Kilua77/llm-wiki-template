#!/usr/bin/env bash
# Run the versioned test suite: every cases/*.sh file, each in its own sandbox.
#
#   tests/run-tests.sh              # everything
#   tests/run-tests.sh publish      # only case files whose name matches
#   JOBS=1 tests/run-tests.sh       # one at a time (default: one per CPU)
#
# A case file passes when it exits 0 (its assertions use lib.sh). Exit code of
# the runner: 1 if any case failed. Requires: bash, python3 + PyYAML, git.
# Optional: jsonschema (schema cases are skipped without it).
set -uo pipefail
HERE="$(cd "$(dirname "$0")" && pwd)"
FILTER="${1:-}"

RESULTS="$(mktemp -d "${TMPDIR:-/tmp}/llm-wiki-run.XXXXXX")"
trap 'rm -rf "$RESULTS"' EXIT
JOBS="${JOBS:-$(getconf _NPROCESSORS_ONLN 2>/dev/null || echo 2)}"

# Cases are independent (each builds its own sandbox), so they run side by side;
# results are printed afterwards, in order.
find "$HERE/cases" -name '*.sh' | sort | while read -r c; do
  if [ -z "$FILTER" ] || [[ "$(basename "$c" .sh)" == *"$FILTER"* ]]; then printf '%s\0' "$c"; fi
done | xargs -0 -r -n 1 -P "$JOBS" bash -c '
  name="$(basename "$2" .sh)"
  bash "$2" >"$1/$name.out" 2>&1; echo $? >"$1/$name.rc"' _ "$RESULTS"

pass=0; fail=0
for rc in "$RESULTS"/*.rc; do
  [ -e "$rc" ] || { echo "no case matches '$FILTER'" >&2; exit 1; }
  name="$(basename "$rc" .rc)"; out="$RESULTS/$name.out"
  if [ "$(cat "$rc")" = 0 ]; then
    pass=$((pass + 1)); printf 'PASS  %s\n' "$name"
    [ -z "${VERBOSE:-}" ] || sed 's/^/      /' "$out"
  else
    fail=$((fail + 1)); printf 'FAIL  %s\n' "$name"
    sed 's/^/      /' "$out"
  fi
done

echo "----------------------------------------"
echo "cases: $pass passed, $fail failed"
[ "$fail" -eq 0 ]
