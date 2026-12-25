# triage.py (CHARTE §5, §8.F) — two mechanical rules, report-only by default.
. "$(dirname "$0")/../lib.sh"

sb=$(new_sandbox)
rm -rf "$sb/bundles"; mkdir -p "$sb/bundles"
long="Sound claim[^src]. $(printf 'A sentence that gives the page some body. %.0s' $(seq 1 25))"
note=$'\n\n[^src]: Source'
page "$sb" _t/concepts/sound     "Sound"     "Ready."            "$long"$'\n\n## Open questions\n\nOne.'"$note"
page "$sb" _t/concepts/disputed  "Disputed"  "Contradicted."     "$long$note" "contested: two sources disagree"
page "$sb" _t/concepts/parked    "Parked"    "In the wrong bundle." "$long$note" "routing_review: { reason: closest fit, since: 2026-09-01 }"
page "$sb" _t/concepts/todo      "Todo"      "Kept on purpose."  "$long TODO: check.$note"
page "$sb" _t/concepts/uncited   "Uncited"   "No citation."      "${long/\[^src\]/}"
page "$sb" _t/concepts/undated   "Undated"   "No dated fact."    "$long$note" "stale_after: 2027-01-01"
page "$sb" _t/concepts/versioned "Versioned" "Names a version."  "Since v2.4.1. $long$note" "stale_after: 2027-01-01"
page "$sb" _t/concepts/pinned    "Pinned"    "Cites code."       "$long$note" "stale_after: 2027-01-01
code_refs:
  - { repo: proj, commit: 4d1a0f2c9b8e7f6a5d4c3b2a1908171615141312, path: src/a.c }"
page "$sb" _t/syntheses/overview "Overview"  "Derived."          "$long [Sound](/concepts/sound.md)$note" "covers: [/concepts/sound.md]"
sed -i 's/^type: Concept/type: Synthesis/' "$sb/bundles/_t/syntheses/overview.md"
regen "$sb"
P="$sb/bundles/_t"; OUT="$TESTS_TMP/triage.out"

cp -a "$P" "$TESTS_TMP/before"
(cd "$sb" && python3 tools/triage.py -v) > "$OUT"
diff -r "$P" "$TESTS_TMP/before" >/dev/null && ok "report only: nothing is written without --apply" || fail "a report changed files"
file_has "$OUT" "can be promoted" "the report announces what it would do"
file_has "$OUT" "contested: 1" "…and why the others are kept"

(cd "$sb" && python3 tools/triage.py --apply) > "$OUT"
file_has "$P/concepts/sound.md" "status: stable" "a sourced, cited draft is promoted, open questions included"
for f in disputed parked todo uncited; do file_has "$P/concepts/$f.md" "status: draft" "$f stays a draft"; done
file_has "$P/syntheses/overview.md" "status: draft" "a synthesis is never promoted by a script"
file_lacks "$P/concepts/undated.md" "stale_after" "an expiry date without a dated fact is removed"
file_has "$P/concepts/versioned.md" "stale_after: 2027-01-01" "a page naming a version keeps its expiry date"
file_has "$P/concepts/pinned.md" "stale_after: 2027-01-01" "a page with code_refs keeps it too (§13.2)"
file_has "$P/concepts/sound.md" "at: 2026-10-13T00:00:00Z" "generated is left alone"
file_has "$P/log.md" "**Lint**: mechanical triage" "the bundle log records the triage"
regen "$sb"; run_lint "$sb"; lint_clean "the result lints clean"
cp -a "$P" "$TESTS_TMP/after"; (cd "$sb" && python3 tools/triage.py --apply) >/dev/null
diff -r "$P" "$TESTS_TMP/after" >/dev/null && ok "a second run changes nothing" || fail "triage is not idempotent"

exit_case
