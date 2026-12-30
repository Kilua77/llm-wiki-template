# The MCP access layer — implementation guide (no code shipped)

An **optional** layer: a small self-hosted MCP server in front of the wiki
repository, giving hosted clients (assistants without a clone) three
purposeful tools instead of raw file-by-file git access. **No part of the
template requires it.** In the nominal setup — a local agent, the project's
code local, often without a forge — you never need this layer at all; it
exists for the case where a hosted assistant should read the wiki and
propose edits token-efficiently.

Design stance: this is an **ergonomics** improvement, not a security one.
The write channel does not change (`propose_edit` rides branch + PR), so the
ruleset, CI and automerge apply unmodified — the server opens no new write
path and cannot bypass any gate.

## 1. Tool contracts

Three tools, calibrated on the charter's own protocol. Their descriptions are the only
documentation most clients will ever read: say what to call first, and what each verdict
means.

### `search_wiki(query, bundle?)`
Plain words, not a regular expression. **Import `tools/search.py`; do not write a second
engine**: `load_ref("origin/main")` → `Index(...)` → `search()` → `render()`. Local and
remote agents then get the same pages in the same order. Keep the index in memory and
rebuild it only when `origin/main` has moved. The answer carries the statuses, the
`WEAK MATCH` / `NOT COVERED` verdict and the linked pages of other bundles.

### `read_page(path, section?)`
One page **as pushed**, not from the working tree: `git show origin/main:<path>`, after a
background fetch the caller never waits for. Path confinement is absolute: no `..`, no
leading `/`, an allowlist of `bundles/**/*.md` plus `CHARTE.md` — traversal attempts are
rejected, not normalized; `raw/` is not served.

- `section` returns one section by its heading, or by its number for the charter. A page
  over ~30 KiB answers with its opening and an outline: the charter alone would otherwise
  fill a small context.
- Pages write `../../<bundle>/…`, which this tool refuses. Add under the page, marked as
  **not part of it**, the full paths of the linked pages of other bundles, both
  directions (`Index.linked(path)`).

### `propose_edit(description, changes, log_entry, actor?)`
Each change is one page: `content` (the whole page, to create it) or `edits` (exact
`old` → `new` replacements, each `old` matching once). **Never ask a model for a unified
diff**: upstream, 4 real calls out of 9 were rejected for a malformed one. Server-side:

1. throwaway worktree at `origin/main`, write the pages;
2. set `generated` from the actor and the clock, write the `log.md` entry, run
   `gen-index.py` — the caller never sends a log or an index;
3. run the lint **before** anything leaves the machine, and return its errors. Both
   ways: `lint.py`, since `--ci` skips the denylist and the next steps put the text on the
   forge; then `lint.py --ci`, which alone refuses a `bundles/_x` sandbox. A
   remote agent never sees a red pull request; it does read an error message;
4. `git add` explicitly, then compare the staged files with the requested ones;
5. commit, push `agent/<harness>/<slug>`, open the **pull request** — never `main`;
6. return the URL, the lint warnings, and for new pages their neighbours in other bundles.

The PR then faces exactly what any remote PR faces: CI, and the automerge's
four conditions or the owner. The server holds no merge power.

## 2. Deployment topology — outbound-only

The server runs on the wiki's host, listening on `127.0.0.1` only, and
reaches the outside through an **outbound tunnel** (e.g. a Cloudflare named
tunnel to a subdomain you control). No inbound port is opened; the host
firewall stays as it was. Alternatives considered and rejected upstream:
reverse-proxying on :443 (an open port for zero benefit) and third-party
tunnel services (a third party in the control path — the same reason
Composio-style delegation was retired there).

The tunnel can be **stopped** at any time (`cloudflared` disabled) with zero
impact on the local loop — the layer is additive by construction.

## 3. AuthN/AuthZ — delegation to the forge

Do not build an identity system; **delegate**:

- The server is a *resource server* per **RFC 9728** (Protected Resource
  Metadata): it advertises its authorization server, which is the forge the
  wiki already uses (GitHub in the reference setup).
- The existing **GitHub App** (the one that opens PRs for remote agents,
  scoped to this repository only) doubles as the authorization server side:
  clients authenticate with the forge, present a token, the server validates
  audience + expiry.
- An **owner allowlist** on top: the server serves a fixed list of accounts
  regardless of what the forge accepts — the wiki's owner decides who reads.
- Tunnel access token kept with the server's own secrets, file mode 600,
  outside the repository.

## 4. Security model, stated plainly

| Concern | Mechanism |
|---|---|
| Path traversal | allowlist + reject (never normalize) `..`/absolute |
| Stale reads | `git show origin/main:` + periodic fetch |
| Unvetted writes | impossible — writes are PRs; CI + automerge unchanged |
| Unknown readers | owner allowlist at the server |
| Audit | the PR trail + `log.md`; a usage counter without content (tool, status, latency, account); searches go to the wiki's own journal, only if the owner enabled it |
| Rate/abuse | per-token rate limits; the tunnel provider's own limits |

## 5. Paid-for pitfalls (each one cost a session upstream)

- **`git commit -a` skips new files.** Every page created through the first version of
  `propose_edit` was silently dropped from its pull request, and the calling agents were
  blamed for incomplete proposals. Stage explicitly, check the list, and test the
  *creation* of a page end to end, not only an edit.
- **A refused client registration looks like silence.** The OAuth layer answers 400 and
  logs nothing: log the reason (callback address, unknown scope) yourself, then add the
  exact address, never a whole domain.
- **"Some valid forge user" is not "the owner".** A token verifier accepts any account of
  the forge; the allowlist is your code.
- **After changing `tools/search.py`, restart the server**: it imported the old one.
- **JWT of a GitHub App is RS256**, not HS256 — the wrong algorithm gives
  opaque 401s from the token endpoint.
- **`git ls-tree` needs directory markers** to walk a tree; missing them
  yields silently empty listings.
- **Pathspec exclusion needs `**`** — `'bundles/**'` vs `'bundles/*'` differs
  one level deep.
- **FastMCP derives the tool schema from the function signature** — custom
  decorators without `functools.wraps` produce empty/wrong schemas and the
  client sees garbage parameters.
- **Tunnel login (headless) expires fast** (~minutes for the interactive
  flow; the downloaded certificate persists — the certificate is the durable
  artifact, not the session).
- **CNAME invisibility**: under a proxied zone, `dig CNAME` shows nothing
  (flattening) — verify with `dig A @1.1.1.1` against the tunnel's edge IPs.
- **Fetch cadence**: `git show origin/main:` is only as fresh as the last
  fetch — schedule it, and state the freshness in `read_page` output if the
  wiki moves fast.
- **Tool descriptions drift from the charter**: re-sync the three tool
  descriptions whenever their grounding § changes, in the same commit.

## 6. Implementation checklist and exit criteria

Build order, each with its exit:

1. Server skeleton (FastMCP or equivalent), bound to `127.0.0.1:<port>`;
   three tools against a **local clone**. *Exit*: a local MCP client lists
   the three tools; `search_wiki` returns the same order as `tools/search.py`;
   a traversal attempt on `read_page` is refused.
2. Real write path: `propose_edit` produces a real branch + PR through the
   GitHub App. *Exit*: a proposal that **creates** a page and links it arrives
   complete and green; a broken link is refused before any push; closing the PR
   leaves no worktree behind (`git worktree prune`).
3. Outbound tunnel + domain. *Exit*: the handshake completes from outside;
   a `kill -9` of the server recovers (< 10 s) through the tunnel's
   health-checked edge.
4. OAuth delegation (RFC 9728) + owner allowlist. *Exit*: a disallowed
   account is refused even with a valid forge token; an allowed one passes.
5. Soak: one week of pilot use with a usage counter (JSONL: tool, ts, ok).
   *Exit*: a hosted assistant answers a knowledge question **citing wiki
   paths**, and a proposed edit arrives as a green PR — merged by automerge
   only if routine.

Keep the server's code **outside the wiki repository** (like the denylist,
it is per-instance configuration, not method), and mirror its README of
operating notes there.
