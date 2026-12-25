# A wiki is never pushed to the template it was cloned from (tools/lib/template-origin.sh).
# The template's repository is played by a local bare one; nothing touches the network.
. "$(dirname "$0")/../lib.sh"

tpl="$TESTS_TMP/acme/wiki-template.git"; mkdir -p "$(dirname "$tpl")"
clone() {  # a clone of the "published" template, origin included
  sb=$(new_sandbox); printf '# comment\nACME/wiki-template\n' > "$sb/.githooks/template-origin"
  : > "$sb/.wiki-template"
  git_sandbox "$sb"; git -C "$sb" branch -M main
  [ -d "$tpl" ] || { git init -q --bare "$tpl"; git -C "$sb" push -q "$tpl" main; }
  git -C "$sb" remote add origin "$tpl"
}
published() { git -C "$tpl" rev-parse main; }
[ -d "$TEMPLATE_ROOT/bundles/example" ] || { echo "  SKIP: initialized wiki, the template cases do not apply"; exit_case; }

clone; before=$(published)
out="$TESTS_TMP/commit.out"; echo "x" >> "$sb/bundles/example/concepts/llm-wiki-pattern.md"
if (cd "$sb" && tools/commit.sh "wiki(example): update — leak" test/x) >"$out" 2>&1; then fail "commit.sh published to the template"; else ok "commit.sh refuses while origin is the template"; fi
file_has "$out" "origin is the template itself" "…and says why"
git -C "$sb" checkout -q -- .

(cd "$sb" && bash tools/init.sh --yes) >"$out" 2>&1 && ok "init.sh succeeds on a plain clone" || { fail "init.sh on a clone"; sed 's/^/      /' "$out"; }
git -C "$sb" remote get-url origin >/dev/null 2>&1 && fail "origin still there" || ok "init.sh detaches origin"
[ "$(git -C "$sb" remote get-url template)" = "$tpl" ] && ok "the template stays reachable as a fetch-only remote" || fail "no template remote"
cmd_fail "a bare git push goes nowhere" git -C "$sb" push
cmd_fail "git push template goes nowhere" git -C "$sb" push template main
[ "$(published)" = "$before" ] && ok "the template received nothing" || fail "the template was modified"

# someone adds the remote back by hand: the hook is the last barrier
git -C "$sb" remote add origin "$tpl"
if git -C "$sb" push -f origin main >"$out" 2>&1; then fail "the hook let a wiki through"; else ok "pre-push refuses an initialized wiki"; fi
file_has "$out" "pre-push: refused" "…and says so"
git -C "$sb" remote set-url origin "$TESTS_TMP/own.git"; git init -q --bare "$TESTS_TMP/own.git"
cmd_ok "pushing to one's own repository works" git -C "$sb" push origin main

# never initialized, but already filled with a bundle of its own
clone; git -C "$sb" config core.hooksPath .githooks
mkdir -p "$sb/bundles/secret"; echo x > "$sb/bundles/secret/log.md"; git -C "$sb" add -A; git -C "$sb" commit -q --no-verify -m wip
cmd_fail "pre-push refuses an uninitialized clone that holds other bundles" git -C "$sb" push origin main
clone; git -C "$sb" config core.hooksPath .githooks; echo "# note" >> "$sb/README.md"; git -C "$sb" commit -qa --no-verify -m doc
cmd_ok "the template itself can still be published" git -C "$sb" push -f origin main

# origin that is the owner's own repository ("Use this template") is left alone
clone; git init -q --bare "$TESTS_TMP/mine.git"; git -C "$sb" remote set-url origin "$TESTS_TMP/mine.git"
(cd "$sb" && bash tools/init.sh --yes) >"$out" 2>&1; [ "$(git -C "$sb" remote get-url origin)" = "$TESTS_TMP/mine.git" ] \
  && ok "init.sh keeps an origin of your own" || { fail "own origin lost"; cat "$out"; }
[ "$(git -C "$TESTS_TMP/mine.git" rev-parse main 2>/dev/null)" = "$(git -C "$sb" rev-parse HEAD)" ] && ok "…and pushes the first commit there" || { fail "first commit not pushed"; cat "$out"; }

# URL spellings
. "$TEMPLATE_ROOT/tools/lib/template-origin.sh"; cd "$sb"
for u in https://github.com/acme/wiki-template https://me@github.com/ACME/wiki-template.git git@github.com:acme/wiki-template.git ssh://git@host/acme/wiki-template/; do
  is_template_remote "$u" && ok "recognised: $u" || fail "not recognised: $u"; done
for u in https://github.com/acme/my-wiki git@github.com:other/wiki-template.git; do
  is_template_remote "$u" && fail "false alarm: $u" || ok "left alone: $u"; done

exit_case
