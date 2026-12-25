# Shared by the session cases (22 to 24): session.sh + commit.sh, CHARTE §8, local
# channel, on throwaway repositories. One case file per mode, so that they can run
# side by side.
. "$(dirname "${BASH_SOURCE[0]}")/lib.sh"

start() {  # $1 = sandbox: a small two-bundle wiki, committed on branch main
  rm -rf "$1/bundles"; mkdir -p "$1/bundles"; rm -f "$1/.wiki-template"
  page "$1" _a/concepts/base "Base" "Ground page about queue workers." "See [other](/concepts/other.md)."
  page "$1" _a/concepts/other "Other" "Second page." "See [base](/concepts/base.md)."
  page "$1" _b/concepts/queue-depth "Queue depth" "How deep a queue of workers may grow." "Alone here."
  regen "$1"; git_sandbox "$1"; git -C "$1" branch -M main
}
add_page() {  # $1 = tree, $2 = slug, $3 = body; page + log entry of the day
  page "$1" "_a/concepts/$2" "$2" "Queue workers, written by session $2." "$3 See [base](/concepts/base.md)."
  python3 - "$1/bundles/_a/log.md" "$2" <<'P'
import sys
p, slug = sys.argv[1:]
t = open(p).read().replace("# Log\n", f"# Log\n\n## 2099-01-01\n* **Creation**: [{slug}](concepts/{slug}.md) (test/test)\n", 1)
open(p, "w").write(t)
P
}
commit() { (cd "$1" && tools/commit.sh "wiki(_a): creation — $2" "test/$2") >"$TESTS_TMP/$2.out" 2>&1; }
show() { sed 's/^/      /' "$TESTS_TMP/$1.out"; }

session_suite() {  # $1 = remote | local
local mode="$1"
sb=$(new_sandbox); start "$sb"; export WIKI_SESSIONS="$TESTS_TMP/sessions-$mode"
tip=main
if [ "$mode" = remote ]; then
  git init -q --bare "$TESTS_TMP/remote.git"; git -C "$TESTS_TMP/remote.git" symbolic-ref HEAD refs/heads/main
  git -C "$sb" remote add origin "$TESTS_TMP/remote.git"; git -C "$sb" push -q -u origin main
  tip=origin/main
fi
A=$("$sb/tools/session.sh" one 2>/dev/null); B=$("$sb/tools/session.sh" two 2>/dev/null)
add_page "$A" one "Page one."; add_page "$B" two "Page two."
if [ ! -e "$B/bundles/_a/concepts/one.md" ] && [ -z "$(git -C "$sb" status --porcelain)" ]; then
  ok "$mode: sessions see neither each other nor the main clone"
else fail "$mode: sessions are not isolated"; fi

commit "$A" one & pa=$!; commit "$B" two & pb=$!
wait $pa && ra=0 || ra=1; wait $pb && rb=0 || rb=1
if [ "$ra$rb" = 00 ]; then ok "$mode: two simultaneous commits both land"; else fail "$mode: a parallel commit failed"; show one; show two; fi
for f in one two; do
  n=$(git -C "$sb" show "$tip:bundles/_a/log.md" | grep -c "concepts/$f.md")
  i=$(git -C "$sb" show "$tip:bundles/_a/concepts/index.md" | grep -c "$f.md")
  [ "$n$i" = 11 ] && ok "$mode: page $f has its log and index entries" || fail "$mode: $f log=$n index=$i"
done
mixed=$(git -C "$sb" show --name-only --format= "$(git -C "$sb" log -1 --format=%H --grep="creation — one" $tip)" | grep -c "concepts/two.md")
[ "$mixed" = 0 ] && ok "$mode: each commit carries its own work only" || fail "$mode: commits are mixed"
[ "$(git -C "$sb" show "$tip:bundles/_a/log.md" | grep -c '^## 2099-01-01')" = 1 ] && ok "$mode: one heading per day after the merge" || fail "$mode: duplicate day heading"
[ -e "$sb/bundles/_a/concepts/one.md" ] && [ -e "$sb/bundles/_a/concepts/two.md" ] && ok "$mode: the main clone follows" || fail "$mode: main clone left behind"
file_has "$TESTS_TMP/one.out" "near bundles/_a/concepts/one.md" "$mode: a new page gets its neighbours in other bundles"

# refused by the lint: undone, work kept
C=$("$sb/tools/session.sh" three 2>/dev/null); before=$(git -C "$sb" rev-parse $tip)
add_page "$C" three "Broken [x](/concepts/nowhere.md)."
if commit "$C" three; then fail "$mode: broken link accepted"; else ok "$mode: a red lint refuses the commit"; fi
[ "$(git -C "$C" rev-parse HEAD)" = "$before" ] && grep -q nowhere "$C/bundles/_a/concepts/three.md" \
  && ok "$mode: …the commit is undone, the files stay" || fail "$mode: refusal left a mess"
"$sb/tools/session.sh" --list > "$TESTS_TMP/list.out"
if grep -q "^dirty 0d .*/three$" "$TESTS_TMP/list.out"; then ok "$mode: --list shows the unfinished session"; else fail "$mode: --list"; cat "$TESTS_TMP/list.out"; fi

# a real conflict: same line changed by a sibling
D=$("$sb/tools/session.sh" four 2>/dev/null)
sed -i 's/^Page one\./Page one, D./' "$D/bundles/_a/concepts/one.md"; commit "$D" four || { fail "$mode: session four"; show four; }
rm "$C/bundles/_a/concepts/three.md"; git -C "$C" checkout -q -- .
sed -i 's/^Page one\./Page one, C./' "$C/bundles/_a/concepts/one.md"
if commit "$C" three; then fail "$mode: conflict accepted"; else ok "$mode: a real conflict is refused"; fi
file_has "$TESTS_TMP/three.out" "same lines" "$mode: …and explained"
file_has "$C/bundles/_a/concepts/one.md" "Page one, C." "$mode: …with the work kept"

# the main clone still works as a writing copy
add_page "$sb" five "Main clone."
if commit "$sb" five; then ok "$mode: committing from the main clone works"; else fail "$mode: main clone commit"; show five; fi

# finished sessions are swept after a day, unfinished ones never
touch -d "-2 days" "$A" "$C" 2>/dev/null || touch -t 202001010000 "$A" "$C"
"$sb/tools/session.sh" six >/dev/null 2>&1
[ ! -e "$A" ] && [ -e "$C" ] && ok "$mode: finished sessions are swept, unfinished ones kept" || fail "$mode: sweep"
}
