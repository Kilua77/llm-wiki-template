# Relations between bundles (CHARTE §4, §7.1) and the checks added with them.
. "$(dirname "$0")/../lib.sh"

sb=$(new_sandbox)
fresh() {
  rm -rf "$sb/bundles"; mkdir -p "$sb/bundles"
  page "$sb" _a/concepts/one "One" "First." "See [two](../../_b/concepts/two.md)."
  page "$sb" _b/concepts/two "Two" "Second." "Text."
}
digest() { page "$sb" "$1" "Digest" "A source." "What it says."; sed -i "s|https://example.org/$1|$2|" "$sb/bundles/$1.md"; }

fresh; regen "$sb"; run_lint "$sb"
lint_clean "../../<bundle>/<dir>/<page>.md is the accepted form"

sed -i 's|(../../_b/|(/../_b/|' "$sb/bundles/_a/concepts/one.md"; run_lint "$sb"
lint_dirty "/../<bundle>/ is refused, even though the file exists"
out_has "must be relative" "…with the form to use"

# one digest per source, whatever its spelling, across bundles
for pair in "https://example.org/paper http://www.example.org/paper/" \
            "https://www.youtube.com/watch?v=abcdefghijk https://youtu.be/abcdefghijk"; do
  fresh; digest _a/references/src "${pair% *}"; digest _b/references/src "${pair#* }"; regen "$sb"; run_lint "$sb"
  lint_dirty "two digests of ${pair% *} in two bundles are refused"
  out_has "already has a digest in another bundle" "…with the reason"
done
sed -i 's/^status: draft/status: deprecated/' "$sb/bundles/_b/references/src.md"; run_lint "$sb"
lint_clean "a deprecated digest does not count"
fresh; digest _a/references/book "https://example.org/book"; digest _a/references/book-ch01-04 "https://example.org/book"; regen "$sb"; run_lint "$sb"
lint_clean "the slices of one book share its URL inside a bundle"

# malformed sources are reported, never a crash
fresh; digest _a/references/src "https://example.org/x"
python3 - "$sb/bundles/_a/references/src.md" <<'P'
import re, sys
p = sys.argv[1]; t = open(p).read()
open(p, "w").write(re.sub(r"^sources:\n  - .*\n", "sources: []\n", t, flags=re.M))
P
regen "$sb"; run_lint "$sb"
lint_dirty "an empty sources list is an error"; out_lacks "Traceback" "…and not a crash"

# citations without a note: a warning, and code is not prose
fresh; printf '\nClaim[^ghost]. Code `[^x]`.\n' >> "$sb/bundles/_a/concepts/one.md"; regen "$sb"; run_lint "$sb"
lint_clean "a citation without a note is a warning"
out_has "without a note at the end of the page: ghost" "…that names it, and only it"

fresh; printf '\nhttps://docs.google.com/document/d/abc\n' >> "$sb/bundles/_a/concepts/one.md"; run_lint "$sb"
lint_dirty "a Google Drive URL is private"; out_has "private Google Drive URL" "…with its own label"

# digests are measured by size, pages by lines
fresh; digest _a/references/big "https://example.org/big"; yes "A line of the digest that is long enough." | head -2000 >> "$sb/bundles/_a/references/big.md"
regen "$sb"; run_lint "$sb"
lint_clean "an oversized digest is a warning"; out_has "split by chapter range" "…that says how to split it"

exit_case
