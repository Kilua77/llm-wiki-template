# The declared audience (CHARTE §2): one line of the charter header, read by the lint.
. "$(dirname "$0")/../lib.sh"

sb=$(new_sandbox)
declare_audience() { sed -i "s|^> Audience:.*|> Audience: $1|" "$sb/CHARTE.md"; run_lint "$sb"; }
probe() { page "$sb" example/concepts/probe "Probe" "Probe page." "$1"; regen "$sb"; run_lint "$sb"; }

# public: the default, whether it is written or not
declare_audience "public (default) — see §2, *Declared audience*"
lint_clean "the line the template ships is accepted"; out_lacks "NOTE  audience" "…and prints nothing new"
internal="See https://www.notion.so/a-page and https://docs.google.com/document/d/abc, on 203.0.113.42."
probe "$internal"
for label in "private Notion URL" "private Google Drive URL" "public IP address"; do out_has "$label" "public: $label refused"; done
sed -i '/^> Audience:/d' "$sb/CHARTE.md"; run_lint "$sb"
lint_dirty "no audience line means public"; out_has "private Notion URL" "…with the same checks"
sed -i 's|^> Version:|> Audience: public\n&|' "$sb/CHARTE.md"

# private: what the group may see passes, and the lint says so
declare_audience "private (the product team) — see §2, *Declared audience*"
lint_clean "private: internal links and public IP addresses pass"
out_has "audience private (the product team):" "…and the lint names the audience"

# secrets, personal data and the denylist never relax
while IFS='|' read -r label text; do
  probe "$text"; out_has "publishability — $label" "private: $label still refused"
done <<'EOF'
email address|Contact someone@somewhere.fr for details.
private key|-----BEGIN RSA PRIVATE KEY-----
API token|Token: AKIAIOSFODNN7EXAMPLE
bearer token|Authorization: Bearer abcdefghijklmnopqrstuvwxyzabcdef
EOF
printf 'zephyr-project\n' > "$TESTS_TMP/deny.txt"
probe "The zephyr-project codename."; lint_clean "private: a term of no list passes"
WIKI_DENYLIST="$TESTS_TMP/deny.txt" run_lint "$sb"; out_has "denylisted term" "private: the denylist still applies"
export WIKI_DENYLIST="$TESTS_TMP/no-denylist-by-default"
run_lint "$sb" --ci; out_has "private denylist NOT checked" "--ci says that it skipped the denylist"

# anything else is refused, and keeps the public checks
probe "$internal"
for value in "the company" "Private" ""; do
  declare_audience "$value"; lint_dirty "unknown audience '$value' refused"
  out_has "starting with \`public\` or \`private\`" "…with the accepted values"
  out_has "private Notion URL" "…and checked as public"
done
declare_audience "public\n> Audience: private"; out_has "needs one" "two audience lines are refused"

exit_case
