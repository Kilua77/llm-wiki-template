# search.py (CHARTE §8.E, §11) — ranking, honest "not covered", links between
# bundles, --near, the opt-in journal. The corpus is built here, so the case also
# runs on an initialized wiki.
. "$(dirname "$0")/../lib.sh"

sb=$(new_sandbox)
rm -rf "$sb/bundles"; mkdir -p "$sb/bundles"
OUT="$TESTS_TMP/search.out"
s() { (cd "$sb" && python3 tools/search.py "$@") >"$OUT" 2>&1; RC=$?; }
first() { grep -m1 '^1\. ' "$OUT"; }
top_is() { case "$(first)" in *"/$1.md"*) ok "$2" ;; *) fail "$2 (first: $(first))" ;; esac; }

# 0. an empty wiki answers, it does not crash
s "anything at all"
[ "$RC" = 0 ] && ok "empty wiki: exit 0" || fail "empty wiki: exit $RC"
file_has "$OUT" "NOT COVERED" "empty wiki: says the topic is not covered"

page "$sb" _net/concepts/retry-with-backoff "Retry with exponential backoff" "Spacing retries so that clients do not overload a recovering server." "Add jitter to every delay. See [timeouts](/concepts/timeout-budgets.md)."
page "$sb" _net/concepts/timeout-budgets "Timeout budgets" "Sharing one deadline across a chain of calls." "Each hop subtracts what it used."
page "$sb" _net/concepts/tls-handshake "TLS handshake" "How a client and a server agree on keys." "Error \"exit 218\" is unrelated but quoted here."
page "$sb" _net/entities/envoy "Envoy proxy" "A sidecar proxy with retries and circuit breaking." "Configures retry budgets."
page "$sb" _db/concepts/idempotent-writes "Idempotent writes" "Why a retried write needs a key the database can recognise." "The key makes a retry safe, as [retry with backoff](../../_net/concepts/retry-with-backoff.md) assumes."
page "$sb" _db/concepts/btree-index "B-tree index" "Ordered index pages and their split cost." "Range scans follow leaf pages."
page "$sb" _db/concepts/old-vacuum "Vacuum tuning" "Dead row cleanup thresholds." "Superseded." "stale_after: 2020-01-01"
page "$sb" _db/concepts/isolation-levels "Isolation levels" "What concurrent transactions may observe." "Snapshot isolation allows write skew." "contested: sources disagree on naming"
page "$sb" _db/references/retry-paper "Retry storms paper" "What the paper says about retry with exponential backoff overload." "Digest."
page "$sb" _ops/concepts/circuit-breaker "Circuit breaker" "Stop calling a failing server until it recovers, instead of a retry." "Half-open state probes the server; clients keep their backoff."
page "$sb" _ops/concepts/log-rotation "Log rotation" "Keeping disk usage bounded." "Rotate by size."
page "$sb" _ops/concepts/retired-tool "Retired pager" "A pager nobody runs any more." "Gone."
sed -i 's/^status: draft/status: deprecated/' "$sb/bundles/_ops/concepts/retired-tool.md"
regen "$sb"
run_lint "$sb"; lint_clean "fixture corpus lints clean"

# 1. plain words, any order, stemming
s "retries exponential backoff";       top_is retry-with-backoff "ranks the right page first"
s "backoff of an exponential retry";   top_is retry-with-backoff "word order and endings do not matter"
s '"exit 218"';                        top_is tls-handshake "a quoted phrase is matched whole"
s "isolation|levels";                  top_is isolation-levels "regular-expression habits degrade to words"

# 2. absent topics are called absent
s "sourdough hydration";               file_has "$OUT" "NOT COVERED" "unknown words: NOT COVERED"
s "sourdough oven server temperature"; file_has "$OUT" "WEAK MATCH" "one shared word: WEAK MATCH"
file_has "$OUT" "absent from the wiki" "…and names the absent words"
file_lacks "$OUT" "Linked pages in other bundles" "no linked page is shown on a weak match"

# 3. status flags
s "vacuum tuning";    file_has "$OUT" "EXPIRED 2020-01-01" "an expired page is flagged"
s "isolation levels"; file_has "$OUT" "CONTESTED" "a contested page is flagged"
s "retired pager";    file_lacks "$OUT" "retired-tool.md" "deprecated pages are hidden"
s --deprecated "retired pager"; file_has "$OUT" "retired-tool.md" "--deprecated brings them back"

# 4. bundles
s --bundle _ops "server"; file_lacks "$OUT" "bundles/_net" "--bundle restricts the results"
s --bundle nowhere "server"; [ "$RC" = 2 ] && ok "unknown bundle: exit 2" || fail "unknown bundle: exit $RC"
s -n 1 "retry with exponential backoff"
file_has "$OUT" "Linked pages in other bundles" "linked pages show under the results"
file_has "$OUT" "bundles/_db/concepts/idempotent-writes.md" "…found through an INBOUND link"
s -n 1 "idempotent writes when a client must retry"
file_has "$OUT" "bundles/_net/concepts/retry-with-backoff.md" "…and through an outbound one"

# 5. --near, for writers
s --near bundles/_net/concepts/retry-with-backoff.md
file_has "$OUT" "linked  bundles/_db/concepts/idempotent-writes.md" "--near lists what is already linked"
file_has "$OUT" "close   bundles/_ops/concepts/circuit-breaker.md" "--near proposes a close page"
file_lacks "$OUT" "references/retry-paper" "--near never proposes a source digest"
s --near bundles/_net/concepts/ghost.md; [ "$RC" = 2 ] && ok "--near on a missing page: exit 2" || fail "--near ghost: exit $RC"

# 6. JSON
s --json "timeout budgets"
python3 -c 'import json,sys; d=json.load(open(sys.argv[1])); assert d["results"][0]["title"]=="Timeout budgets" and not d["weak"]' "$OUT" \
  && ok "--json is parsable and carries the verdict" || fail "--json malformed"

# 7. the journal is opt-in, private, and purged
J="$TESTS_TMP/journal"
WIKI_STATE_DIR="$J" s "timeout budgets"; [ ! -e "$J" ] && ok "no directory, no journal" || fail "journal created without opt-in"
mkdir -p "$J"; echo '{"ts": "2020-01-01T00:00:00+00:00", "query": "ancient"}' > "$J/search.jsonl"
WIKI_STATE_DIR="$J" WIKI_AGENT=some/agent s "sourdough hydration"
file_has "$J/search.jsonl" '"agent": "some/agent"' "the journal records the caller"
file_has "$J/search.jsonl" '"weak": true' "…and the verdict"
file_lacks "$J/search.jsonl" "ancient" "entries older than 90 days are purged"
WIKI_STATE_DIR="$J" WIKI_SEARCH_LOG=off s "not journaled"; file_lacks "$J/search.jsonl" "not journaled" "WIKI_SEARCH_LOG=off is honoured"
rm "$J/search.jsonl"; WIKI_STATE_DIR="$J" s "timeout"
[ "$(stat -c %a "$J/search.jsonl" 2>/dev/null || stat -f %Lp "$J/search.jsonl")" = 600 ] && ok "journal is chmod 600" || fail "journal mode"

# 8. a session worktree uses the main clone's journal, not one of its own
git_sandbox "$sb"; git -C "$sb" worktree add -q --detach "$TESTS_TMP/wt-one"
where() { (cd "$1/tools" && env -u WIKI_STATE_DIR python3 -c 'import search; print(search.state_dir())'); }
[ "$(where "$sb")" = "$(where "$TESTS_TMP/wt-one")" ] && ok "one journal per wiki, whatever the worktree" || fail "journal path differs in a worktree"

# 9. the measuring script: green on good questions, red on wrong ones
cat > "$TESTS_TMP/gold.json" <<'G'
{"covered": [{"q": "retry exponential backoff", "pages": ["retry-with-backoff"]}, {"q": "range scan leaf pages", "pages": ["btree-index"]}],
 "absent": ["sourdough hydration", "medieval tapestry"],
 "linked": [{"q": "idempotent writes when a client must retry", "page": "retry-with-backoff"}]}
G
cmd_ok "measure-search passes on right answers" python3 "$sb/tests/measure-search.py" --gold "$TESTS_TMP/gold.json"
sed -i 's/"btree-index"/"log-rotation"/' "$TESTS_TMP/gold.json"
cmd_fail "measure-search fails on wrong answers" python3 "$sb/tests/measure-search.py" --gold "$TESTS_TMP/gold.json"

exit_case
