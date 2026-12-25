# commit.sh when origin is empty or unreachable, and the lock shared by sessions.
. "$(dirname "$0")/../lib-sessions.sh"

# offline: the commit is kept, and the same command pushes it later
sb=$(new_sandbox); start "$sb"; export WIKI_SESSIONS="$TESTS_TMP/sessions-off"
git init -q --bare "$TESTS_TMP/off.git"; git -C "$sb" remote add origin "$TESTS_TMP/off.git"
add_page "$sb" first "First."
if commit "$sb" first; then ok "an empty remote accepts the first push"; else fail "first push to an empty remote"; show first; fi
mv "$TESTS_TMP/off.git" "$TESTS_TMP/away.git"; add_page "$sb" later "Later."
commit "$sb" later && fail "offline commit reported as published" || ok "offline: exits non-zero"
file_has "$TESTS_TMP/later.out" "kept locally" "…and says the commit is kept locally"
mv "$TESTS_TMP/away.git" "$TESTS_TMP/off.git"
commit "$sb" later && [ "$(git -C "$TESTS_TMP/off.git" rev-parse main)" = "$(git -C "$sb" rev-parse HEAD)" ] \
  && ok "back online: the same command pushes it" || { fail "pending commit not pushed"; show later; }

# the lock is named after the wiki: every session of one wiki shares it
S=$("$sb/tools/session.sh" lock-check 2>/dev/null); exec 9>"/tmp/llm-wiki.$(basename "$sb")"; flock 9
add_page "$S" locked "Locked."
(cd "$S" && env -u WIKI_LOCK timeout 2 tools/commit.sh "wiki(_a): creation — locked" test/lock) >/dev/null 2>&1
[ $? = 124 ] && ok "a session waits for the wiki's lock" || fail "a session took a lock of its own"
flock -u 9; exec 9>&-; rm -f "/tmp/llm-wiki.$(basename "$sb")"

exit_case
