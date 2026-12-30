# Wiki charter

> **Single contract.** Every agent (Claude Code, Hermes, claude.ai, or any other) that
> reads from or writes to this repository follows this document to the letter. Local
> agent skills are only on-ramps that point here. Every convention change happens HERE
> first, in a dedicated commit — never in local skills.
>
> Version: template 2.2, derived from Charte v2.3 (2026-12-25) and template 2.1 ·
> Bundle format:
> [OKF v0.2](https://github.com/GoogleCloudPlatform/knowledge-catalog/blob/main/okf/SPEC.md) ·
> Pattern: [LLM Wiki (Karpathy)](https://gist.github.com/karpathy/442a6bf555914893e9891c11519de94f) ·
> Audience: public (default) — see §2, *Declared audience*
>
> Template lineage: this charter is an instance-neutral English derivation of a
> production charter (v2.3). Upstream and template evolve separately — see
> `docs/METHOD.md` §8 for how to carry a change across, and for what each version changed.

**AGENT CARD — enough to search and for everyday writing.** It summarizes the contract;
when in doubt, the section it cites is authoritative. Read only the section you need, not
the whole document: `sed -n '/^## 5\./,/^## 6\./p' CHARTE.md`.

*Search — before answering any knowledge question.*

1. `tools/search.py "plain words"`, in the language of the pages. Pages come back ranked,
   with their status.
2. Read the first 1 to 3, then answer **citing their paths**.
3. `WEAK MATCH` or `NOT COVERED`: rephrase once, then say that the wiki does not cover
   the subject.
4. `EXPIRED`: re-verify the fact before relying on it. `CONTESTED`: say so.
5. `Linked pages in other bundles`: pages an agent judged worth linking to the first
   results. Open one when the question goes beyond a single bundle.

*Decide whether to write.* Is the knowledge **durable** (true in 6 months), **reusable**,
**non-trivial** and **releasable as-is** (§2)? A single "no": do not write it here.
Updating a page beats creating one. Useful to several bundles? **One page only**, the
others link to it (§7.1).

*Write, with a clone.*

1. `cd "$(tools/session.sh <slug>)"`: a working copy of your own, up to date, invisible
   to the others.
2. Write the page: template §6.1, impersonal voice, one citation `[^id]` per claim. Link
   it from at least one existing page, then run `tools/search.py --near <page>` for its
   neighbours in other bundles. Set `generated`. If a synthesis covers the page
   (`covers`), reread and update it too (§6.5).
3. Add a line at the top of `log.md` (§9).
4. `tools/commit.sh "wiki(<bundle>): <action> — <object>" "<agent>/<model>"`. If it
   refuses, nothing was published: fix, run again.

*Write, without a clone.* Branch and pull request, or the wiki's MCP server if there is
one (§8). Never `main`.

*Which section to read.*

| You want to… | Section |
|---|---|
| choose the bundle of a new page | §3 (inventory), then §7 |
| write knowledge that several bundles need | §7.1 |
| fill in the frontmatter | §5 |
| ingest a source, a book | §6.2, §6.3, §8.A |
| ingest a Word or PDF document | §13.5 |
| record a decision or a constraint, cite code, map a codebase | §13 |
| merge or deprecate a page | §8.C, §8.D |
| touch a synthesis | §6.5 |
| propose a bundle | §6.4, §10 |

*Never.* Modify `raw/` or an `index.md` · rewrite a log entry · create a bundle or a
synthesis without the owner's explicit "yes" (silence means no) · write a secret or a
private name, or a machine identifier or a URL that the declared audience may not see
(§2) · set `verified` without a real verification · commit without `tools/commit.sh` ·
read or cite the denylist. Full list: §12.

---

## 1. Mission and boundaries

This repository is a **knowledge wiki maintained by agents**: consolidated declarative
knowledge, organized by subject into OKF *bundles*. Agents read, write and maintain; the
owner curates sources and arbitrates. A page states **what is known about a subject,
across all sources** — not what a single source says (that is the role of `references/`),
not a journal, not a todo-list.

**What the wiki is not**:

- **Not a capture surface.** Content captures go to the owner's capture system, not here.
- **Not an action system.** No tasks, no agenda, no daily notes.
- **Not a personal memory.** Observations about the owner go to the agents' conversational
  memory, never here (see §2).
- **Not a configuration repository.** Operational details of a specific machine or account
  stay in their private supports.

**Language**: English by default (page content, titles, tags, frontmatter). Exception: a
subject with a purely non-English context (e.g. French administration, French law) may be
written in that language. The charter language follows the repository language — this
template ships in English.

## 2. Publishability and anonymization

**Absolute rule: everything that enters a bundle is deemed releasable tomorrow, as-is,
to the wiki's declared audience.** No restructuring should be necessary before release.
A true but non-anonymizable piece of information **does not go to the wiki**.

**Declared audience.** "Releasable" means: sharable as-is, tomorrow, with the declared
audience. The owner declares it in one place, the `Audience:` line of the charter header,
and the lint reads its first word:

- `public`: anyone. The default, also when the line is missing;
- `private`: a closed group, named after the word:
  `Audience: private (the product team)`. Instance identifiers and internal URLs are then
  judged against that group, and the lint stops refusing Notion and Google Drive links
  and public IP addresses.

Any other word is refused. Two categories remain absolute regardless of audience:
**secrets** and **personal data** never enter the wiki, in any form. The mechanics are
unchanged — anonymize while writing, lint scan, private denylist (which then carries the
confidential motifs of the declared audience).

Forbidden in every file of `bundles/` and `proposals/` (*Instance identifiers* and
*Private URLs*: unless the declared audience may see them):

| Category | Forbidden examples | Releasable form |
|---|---|---|
| Identity of the owner and private third parties | first/last name, email, accounts, handles; names of contacts, recruiters | Impersonal writing ("the operator", passive voice, or nothing). *Public* authors of sources remain cited |
| Instance identifiers | hostname, IP, non-standard port, `/home/<user>/…` paths, machine IDs, contracted provider | "a small VPS (2 vCPU, 8 GB RAM, no GPU)" — the transferable knowledge only |
| Private URLs | Notion links, Google Drive, internal dashboards | Cite a source the audience can open; failing that, `observation` (see §5, `sources`) |
| Private life | health, schedule, relationships, personal administrative situation | Nothing — private support |
| Secrets | API keys, tokens, passwords, seeds | Nothing, never, in any form |

**Before → after examples**:

- ❌ "On homesrv01, AcmeAgent runs six gateways" → ✅ "A typical self-hosted deployment
  runs each profile as a systemd user service"
- ❌ "SSH on port 2200 with fail2ban" → ✅ "SSH on a non-default port, brute-force
  protection enabled"
- ❌ "Alice's capture database feeds the wiki" → ✅ "A capture inbox (e.g. a Notion
  database) can feed ingestion via webhook"

**Anonymize while writing, not after.** If you hesitate about the releasability of a
detail: do not write it, or ask the owner.

**Enforcement**: the lint (§8, operation F) scans secrets and personal motifs. The private
denylist lives **outside the repository** (`~/.config/wiki-lint/denylist.txt`, or whatever
`$WIKI_DENYLIST` points to) — never copy it, cite it or commit it. CI only applies generic
patterns, and says so in its last line; the denylist is the one check that structurally
cannot leave the machine. Several wikis on one machine: one list each (`docs/SETUP.md` B8).

## 3. Bundle inventory

**Mandatory first consultation to route a piece of information.** A directory under
`bundles/` that does not appear in this table is a wild bundle: the lint fails. A row is
added here only after explicit owner validation (§10).

<!-- Each row is one validated bundle. The markers below are parsed by tools/lint.py
     and tools/new-bundle.sh — keep them byte-for-byte. -->
<!-- inventory:start -->
| Bundle | Scope (one sentence) | Out of scope (does NOT go here) | Status |
|---|---|---|---|
| `example` | The LLM wiki pattern itself and the §13 engineering conventions — a demonstrative bundle exercising every directory type (concept, entity, reference, raw with content_sha256, log with Query-miss) and every engineering field (Decision and Constraint pages with pinned code_refs, a real document ingestion with source_file/conversion) | Any real knowledge — this bundle is a live format demo with small public-source examples, removed by `tools/init.sh`; your first real bundle comes from a §10 proposal | Demonstrative (removed at init) |
<!-- inventory:end -->

## 4. Layout and naming

```
bundles/<name>/
├── index.md          # bundle root — GENERATED by tools/gen-index.py — DO NOT EDIT
├── log.md            # append-only bundle journal (§9)
├── concepts/         # ideas, methods, patterns          + GENERATED index.md
├── entities/         # tools, services, organizations    + GENERATED index.md
├── syntheses/        # cross-cutting analyses            + GENERATED index.md
├── references/       # one ingested source = one digest  + GENERATED index.md
└── raw/              # IMMUTABLE sources as markdown     + GENERATED index.md
```

- Files in `kebab-case.md`, **one subject = one file**. The OKF ID of a concept is its
  path without `.md`.
- **Links.** Inside the bundle: `/concepts/x.md`, from the bundle root. To another
  bundle: `../../<bundle>/<dir>/<page>.md` (`../<bundle>/…` from `log.md`). The form
  `/../<bundle>/…` is refused by the lint. OKF only defines internal links and tolerates
  the others: a bundle released on its own stays valid.
- `raw/`: `YYYY-MM-DD-<slug>.md`. Immutable after ingestion — a new version of a source
  is a new dated file, never a rewrite.
- Extra sub-directories are possible if a bundle needs them (e.g. `playbooks/`): declare
  them in the bundle proposal or via a commit explained in `log.md`.
- Binaries never enter the repository. A binary source (DOCX, PDF, EPUB…) is ingested
  as **converted markdown** with the original's hash and out-of-repo reference recorded
  in the raw header (§13.5); large documents are split chapter by chapter at
  conversion. git-lfs remains an owner-decided exception — ask before ever committing
  a binary.

## 5. Frontmatter — field by field

OKF v0.2 model. Values in English. Machine-readable counterparts of this table live in
`schemas/`; copyable page skeletons live in `templates/`. When this section changes, the
schemas and templates change in the same commit.

| Field | Requirement | Format and rules |
|---|---|---|
| `type` | **Required** (the only field OKF itself requires) | One of: `Concept`, `Tool`, `Service`, `Practice`, `Person`, `Organization`, `Synthesis`, `Reference`, `Playbook`, `Raw Source`. A new type: propose it through a commit (detail in the log), the weekly lint consolidates |
| `title` | Required here | Human-readable name of the subject |
| `description` | Required here | **One sentence.** It is the index line: agents scan title+description before opening |
| `tags` | Required here (≥1) | Kebab-case list: `[ai-llm, self-hosting]`. A new tag is allowed if no existing one fits; flag it in the commit message |
| `status` | Required here | `draft` (medium confidence, incomplete, open contradiction) · `stable` · `deprecated` (kept for the record). `tools/triage.py` moves to `stable` every draft with a source URL, citations, no contradiction (`contested`) and no `routing_review`. An *Open questions* section does not hold a page back: saying what is not known is normal in a sound page. To keep a draft, set `contested` or leave a `TODO` in the body |
| `stale_after` | Required if the knowledge is dated | `YYYY-MM-DD`. Any page citing a version, a service state, a price, a dated figure MUST carry one; the others **carry none** (`tools/triage.py` removes it, except next to `code_refs`) |
| `generated` | Required here | `{ by: <actor>, at: <ISO-8601> }` — `at` = last significant edit |
| `verified` | Forbidden except after real verification | `{ by: <actor>, at: <date> }` (or a list). `human:` = human review, reserved for the owner or on their explicit instruction. An agent re-checking against an independent source puts its own actor (= the "machine-confirmed" tier). NEVER set `verified` when creating the page |
| `covers` | **Required on a synthesis** (§6.5), forbidden elsewhere | List of paths to the pages the synthesis derives from: `/concepts/x.md`, or `../../<bundle>/…` for a page of another bundle. The lint checks their existence, their linkage in the body, the absence of a synthesis among them, and that the synthesis is not behind their `generated.at` |
| `routing_review` | Required if the page was **parked in the closest fit** (§7, step 3) | `{ reason: <one sentence>, candidate: <suspected bundle, or omitted>, since: YYYY-MM-DD }`. Marks a page whose current bundle is a best fit, not a right fit. The lint lists them on every run; the weekly lint (§8.F) and every new-bundle validation (§10) re-judge them. It is removed — the log entry says so — as soon as the page is relocated or the attachment becomes final |
| `contested` | Optional — open contradiction | `true`, or a short sentence describing the between-sources contradiction affecting the core of the page (generalizes §7, step 5, when *Open questions* is not enough to flag it). The weekly lint (§8.F) lists `contested` pages and resolves them by rotation; it is removed as soon as the contradiction is settled (pages updated, or `deprecated`) |
| `code_refs` | **Required on `type: Decision`** (§13), optional elsewhere | List of code references `{repo, commit, path, lines?, note?}` — full grammar §13.2. A page carrying `code_refs` MUST also carry `stale_after`: a pinned commit IS a version |
| `applies_to` | Optional (recommended on Decision/Constraint) | List of bundle-relative paths to the system areas the knowledge is about — same path grammar as `covers`, but a plain link with **no** derivation coupling: only existence is checked. Not a duplicate of `covers`, not `affects` |
| `source_file` | Required on a raw ingested from a **binary document**, forbidden elsewhere | `{name, sha256, stored_at, size_bytes?}` — the ORIGINAL binary's hash (the dedup key for documents) and its out-of-repo location. Always appears together with `conversion` (§13.2) |
| `conversion` | Same rule as `source_file` — the pair is inseparable | `{tool, date}` — what converted the binary to markdown, and when. Records the conversion chain so a later re-ingestion can reproduce it |
| `sources` | Required (≥1) | List: `{ id: <stable-slug>, resource: <URL the declared audience can open>, title, author, last_modified }`. `resource` required per entry. Direct observation without such a URL: `{ id: observation, resource: "observation:<YYYY-MM>", title: "Direct observation" }` — never a URL that audience cannot open (§2) |

Classic mistakes to avoid: frontmatter without its closing dashes; `stale_after` as a
datetime (it is a date); `verified` set at creation; `sources` with a URL the
audience cannot open; tags in Title Case.

## 6. Templates (copy as-is)

### 6.1 Knowledge page (`concepts/`, `entities/`, `syntheses/`…)

```markdown
---
type: Tool
title: Example Tool
description: One sentence saying what this page covers and why it matters.
tags: [ai-llm]
status: stable
stale_after: 2027-02-01
generated: { by: <agent>/<model>, at: 2026-01-15T10:00:00Z }
sources:
  - id: official-docs
    resource: https://example.org/docs
    title: Official documentation
    author: Example Org
    last_modified: 2026-06-01
---

[Self-contained summary, 2–5 sentences. A hurried agent stops here.]

## Details

Every factual claim carries an inline citation[^official-docs]. Internal links
are bundle-relative: [Other Concept](/concepts/other-concept.md).

## Open questions        <!-- optional: uncertainties, unresolved contradictions -->

[^official-docs]: Official documentation
```

### 6.2 Source digest (`references/`)

Identical, with `type: Reference`, `sources[0].resource` = **canonical URL of the source**
(deduplication key: always check that no existing reference, **in any bundle**, carries
this URL before creating one), and a body that summarizes **what this source says** (not
what we know about the subject).

**Books and long reports.** Beyond 64 KiB, the digest is split by chapter range:
`references/<slug>.md` keeps the canonical URL and becomes the table of chapters; each
slice lives in `references/<slug>-chNN-MM.md`, with the same `sources`, a description
naming its chapters and a link to the entry page. Knowledge pages cite the entry page.

### 6.3 Header of a `raw/` file

```markdown
---
type: Raw Source
title: <original title>
description: Raw capture of <source>, ingested YYYY-MM-DD. Immutable.
tags: [raw]
status: stable
content_sha256: <sha256 of the converted body, without the frontmatter>
generated: { by: <actor>, at: <ISO-8601> }
sources:
  - { id: origin, resource: <origin URL the audience can open>, title: <title> }
---
[converted content, unretouched]
```

`content_sha256`: fingerprint of the converted body, set **at ingestion only** — the raw
being immutable, it is never recomputed. Before ingesting a URL, the agent compares the
hash of the freshly fetched content against the `content_sha256` of existing raws for the
same URL: identical → the source has not changed, no need to re-ingest (at most update the
reference's `last_modified`); different → new dated file, never a rewrite.

**Raw ingested from a binary document** (DOCX, PDF, EPUB… — §13.5): the header gains
the inseparable pair `source_file` / `conversion` (required, §13.2, and forbidden on
every other type):

```yaml
source_file:
  name: <basename of the original binary>
  sha256: <sha256 of the ORIGINAL binary — the document dedup key>
  stored_at: <URL of the original that the audience can open, or "storage:<slug>">
conversion:
  tool: "<converter and version, e.g. 'pdftotext 24.04.0 (poppler)'>"
  date: YYYY-MM-DD
```

Deduplication for documents uses the **binary's** hash, mirroring the `content_sha256`
rule: before ingesting a document, compare its sha256 against the `source_file.sha256`
of existing raws — identical → do not re-ingest; different → new dated file.

### 6.4 Bundle proposal (`proposals/YYYY-MM-DD-<slug>.md`)

```markdown
---
type: Bundle Proposal
title: <proposed name>
description: One-sentence scope of the proposed bundle.
status: draft
generated: { by: <actor>, at: <ISO-8601> }
---

## Motivation        — why no existing bundle fits (cite the inventory)
## Scope             — one sentence; ## Out-of-scope — what will not go there
## Tree              — planned sub-directories if they differ from the standard layout
## Initial pages     — 3 to 5 candidate pages (title + description)
## Overlaps          — overlaps with existing bundles and how they are arbitrated
```

### 6.5 Synthesis (`syntheses/`) — a derived page, special regime

A synthesis is the **only type of page derived from other pages of the wiki**. It
duplicates by construction and silently rots when its inputs move: it therefore obeys a
stricter regime than other pages.

**When to write one — never spontaneously.**

1. It answers **a question no single page answers** (relations, trade-offs, order of
   operations, contradictions between sources). Additivity test: remove every sentence
   that reformulates an existing page; if nothing remains, the page must not exist.
2. The theme already counts **≥ 5 pages**, in the bundle or spread over several. A
   synthesis is never the first page of a subject: structure is a **consequence** of
   content, never a precondition.
3. **Explicit owner approval, as for a bundle (§10) — silence means no.** The agent
   proposes (in conversation, on its channel, or by PR), the owner decides. One synthesis
   per theme: updating > creating.
4. It does not replace `index.md`, which already lists titles and descriptions and always
   stays current. A synthesis that **enumerates** the pages of the bundle is redundant:
   that is the main anti-pattern.
5. **A question that spans several bundles**: the synthesis lives in the bundle where the
   question arises, and its `covers` cites the pages of the others. The same invariants
   apply: modifying a covered page means updating the synthesis, whatever its bundle
   (`grep -l "<page>.md" bundles/*/syntheses/*.md`).

**Writing order (hard rule).** Write **first in the detail page**, only then summarize in
the synthesis. Never the other way: nothing may exist solely in a synthesis.

**Specific frontmatter.**

```yaml
type: Synthesis
status: draft              # `stable` only after human review (verified human:)
covers:                    # REQUIRED — the pages it derives from
  - /concepts/page-a.md
  - ../../<bundle>/entities/page-b.md   # a page of another bundle
generated: { by: <actor>, at: <ISO-8601> }
stale_after: <YYYY-MM-DD>
```

**Invariants checked by the lint** (`tools/lint.py`):

- `covers` non-empty, every target exists **and is linked in the body**;
- **never a synthesis of a synthesis** — an entry of `covers` cannot be a synthesis;
- **derived freshness**: if the `generated.at` of a covered page is more recent than that
  of the synthesis, it is **behind** → error, reread and update (the review updates
  `generated.at`, which clears the flag);
- **a synthesis is never a source**: no page may cite it in `sources` (this is what cuts
  the derivation loop);
- `status: stable` requires a `verified` entry with a `human:` actor — without human
  review, the synthesis stays `draft`.

**Computed drift (the lint does it, nobody does it by hand).** Two informational signals
complete the invariants above:

- *synthesis adrift from its theme* — pages sharing the synthesis's tags are not in
  `covers`: it has drifted from its subject (extend `covers`, or tighten scope and tags).
  A **new page does not rot** a synthesis, it makes it incomplete: this signal is what
  catches it.
- *tag X has N pages and no synthesis* — a theme has reached the §6.5 threshold without a
  synthesis. The lint **proposes**, it creates nothing: the decision stays with the owner.

**Who does what**, to remove all ambiguity: the **lint** evaluates and alerts on every
commit; the **agent that modifies a covered page** updates the synthesis in the same
commit (the lint refuses the commit otherwise); the **weekly lint** (§8.F) catches up with
drift and relays proposals; the **owner** alone authorizes creation and grants `stable`.

Body: the summary of a covered page reuses its **lead summary**, not its detail. The
synthesis **augments** the pages, it does not replace them: every claim remains
verifiable in the covered page, which keeps its citations.

### 6.6 Decision (`concepts/`, engineering — §13)

An architecture decision in the ADR sense: context, choice, consequences.

```markdown
---
type: Decision
title: <the decision, phrased as a stance — "X does Y (published design decision)">
description: One sentence: what was decided and the dominant reason.
tags: [<kebab-case>]
status: stable
stale_after: YYYY-MM-DD          # REQUIRED — a Decision cites pinned code
generated: { by: <actor>, at: <ISO-8601> }
code_refs:                       # REQUIRED on a Decision (§13.2)
  - repo: <URL the audience can open, or bare local slug>
    commit: <full 40-hex sha>
    path: <relative path, no leading slash>
    lines: 120-142               # optional
applies_to:                      # optional, recommended
  - /concepts/<related-area>.md
sources:
  - id: <slug>
    resource: <URL the audience can open, or observation:YYYY-MM>
    title: <source title>
---

[Self-contained summary, 2–5 sentences. A hurried agent stops here.]

## Context        — the forces at play: constraints, options considered, why now

## Decision       — what was chosen, phrased unambiguously

## Consequences   — what becomes easier, what becomes harder, what we accepted

## Open questions <!-- optional -->
```

### 6.7 Constraint (`concepts/`, engineering — §13)

A hard limit that bounds the system — platform, standard, quota, correctness invariant.
Distinct from a `Concept`: a boundary, not an idea.

```markdown
---
type: Constraint
title: <the constraint, phrased as a bound — "X must/never Y">
description: One sentence: the bound and what it constrains.
tags: [<kebab-case>]
status: stable
stale_after: YYYY-MM-DD          # required if the bound can move (quota, version…)
generated: { by: <actor>, at: <ISO-8601> }
applies_to:                      # optional, recommended
  - /concepts/<area>.md
code_refs:                       # optional — where the invariant lives in code/tests
  - repo: <URL the audience can open, or bare local slug>
    commit: <full 40-hex sha>
    path: <relative path>
sources:
  - id: <slug>
    resource: <URL the audience can open, or observation:YYYY-MM>
    title: <source title>
---

[Self-contained summary: the bound, its source, and what it forbids. A hurried agent stops here.]

## Details        — origin of the bound (spec, platform, measurement), exact scope,
                  what it rules out — with inline citations[^<slug>]

## Open questions <!-- optional -->
```

## 7. Writing decision tree

Run in order, on every urge to write:

1. **Does it need to be written somewhere?** The information must be **durable** (still
   true in 6 months), **reusable** (another conversation could benefit) and **non-trivial**
   (not findable in 10 s). Otherwise: conversational memory (personal-contextual), the
   owner's action system (operational), or nothing.
2. **Is it releasable to the declared audience, or anonymizable to it?** (§2). Not
   anonymizable → private support, STOP.
   Anonymizable → anonymize **now**, while writing.
3. **Which bundle?** Consult the inventory (§3). "None fits" is judged **after reading
   the `index.md` of candidate bundles**, not from memory — the index lists titles and
   descriptions, it is authoritative. None fits → "new bundle" process (§10) and **create
   nothing while waiting**; failing that, park in the closest bundle — and then
   **mandatory** `routing_review` in the frontmatter (§5, with the reason and the
   suspected bundle if one is identifiable), flag it in the commit message and say it in
   the log entry. A page parked by default without `routing_review` is invisible to
   review: that is the debt we refuse to create.
4. **Existing page or new one?** Mandatory search before creation (§11; try two
   phrasings). **Update > create.** Duplicate discovered → `merge` operation (§8.C).
5. **Which status?** `draft` if medium confidence or open contradiction; `stable`
   otherwise; `stale_after` set if the knowledge is dated. Contradiction between sources:
   do not settle silently → *Open questions* section, plus `contested` and `draft` if the
   core of the page is affected.

### 7.1 Knowledge that several bundles need

**A piece of information has a single page, in a single bundle; the others lead to it
with a link.** Copied, it would be corrected in one place and wrong in the other.

**The home bundle** is the one where you would go to correct the fact if it changed. When
in doubt: the one with the most general subject.

| Situation | What to do |
|---|---|
| The same fact serves several bundles | One page in the home bundle. From the others, a link in the sentence where the fact serves |
| A general principle and its application | Two pages. The application refers to the principle without re-explaining it |
| One source feeds several bundles | A single digest (`references/`), in the bundle it concerns most. Every page that uses it cites it and links the digest |
| A price, a version, a dated figure | Written in the home page only, never copied |
| The answer confronts pages of several bundles | A synthesis (§6.5), **with the owner's explicit approval** |

**Finding the neighbours**: `tools/search.py --near <page>` lists the pages of other
bundles already linked, then the closest ones that are not. These are computed
candidates, and many of them do not belong: link only the one that a reader of the page
would gain from opening. `commit.sh` recalls these neighbours for new pages, without
blocking anything.

**Writing the link** (form: §4):

- the sentence says **why** to go there; a link without a reason helps nobody;
- **one direction is enough** between bundles, where it serves the reader: the search
  shows inbound links too;
- do not name the bundle in the sentence: the name becomes wrong when the page moves;
- adding a link does not change what the page says: `generated` and `verified` stay as
  they are. One log line in every bundle where a page is modified.

## 8. The six operations

Every write operation ends **within the same session**: update of the bundle's `log.md`
(§9), then one commit through the appropriate channel. **Work left uncommitted is
invisible** — to the other agents, to CI, to the weekly lint (§8.F, which detects and
reports any unclean `git status`). If a piece of work cannot be finished, committing it
as `status: draft` is always better than leaving it hanging. **Two write channels exist,
and they share the same lint.**

- **Local channel** — the agent has the repository. **One writing session = one working
  copy**: `cd "$(tools/session.sh <slug>)"` opens a worktree at the latest state of
  `main`; two sessions never see each other's unfinished files, and the main clone
  remains the copy everyone reads. Then **`tools/commit.sh "<message>" "<actor>"`**:
  under a lock, it commits the current copy, rebases it on `main`, regenerates the
  indexes, lints the result and pushes (without a remote, the commit lands on the main
  clone's branch). If it refuses (red lint, or the same line changed elsewhere), nothing
  was published and the files stay in place. The same slug reopens an unfinished session;
  finished ones are tidied away by themselves. Committing from the main clone remains
  possible, but takes everything that lies there.
- **Remote channel** — the agent only has the git API (no clone, no shell): **never
  write on `main`.** Create a branch `agent/<actor>/<slug>`, write the files there, open
  a **pull request**. CI replays exactly the same lint (`lint.py --ci`). The merge of a
  **routine** PR is automated: the daily cron `tools/automerge.sh` merges only if **all
  four conditions hold** — CI checks green at the head commit; full local lint passed
  **private denylist included**, replayed on the PR in a throwaway worktree; diff
  touching **nothing structural** (charter, `*/syntheses/*`, `proposals/*`,
  `.github/`+`tools/`, any bundle that does not exist yet on `main`); PR mergeable and
  not a draft. Everything else is **held and reported** — never force-pushed, never
  closed: merging anything non-routine remains an owner gesture, and that is where the
  review happens. `tools/review-prs.sh` (report-only) remains the way for a local agent
  to replay the full lint, denylist included, on open PRs at any time. Two constraints
  specific to this channel, because the index generator cannot run there: **touch no
  `index.md`** (§12.2 remains whole — CI regenerates them, and re-commits them itself
  after the merge) and **carry the actor in the commit message** (`Acting-Agent:
  <actor>`), the branch alone not being enough to identify it. A wiki MCP server, if you
  build one (`docs/guides/MCP-SERVER.md`), rides this same channel: it takes page
  contents or exact replacements, writes the log and the indexes itself, and lints
  **before** it opens the pull request.

**The template is not a channel.** A wiki is never pushed to the repository it was cloned
from: `tools/init.sh` detaches that remote, `tools/commit.sh` and the `pre-push` hook
refuse it. A force-push does not take a public commit back.

### A. `ingest` — a source enters the wiki

1. Convert the source to markdown → `bundles/<b>/raw/YYYY-MM-DD-<slug>.md` (header §6.3).
   Large document: one file per chapter. A binary document (DOCX, PDF, EPUB…) goes
   through the §13.5 pipeline — its raw header additionally records `source_file` and
   `conversion`.
2. Dedup: `grep -rl "<URL>" bundles/*/references/` — if a reference already exists, **in
   any bundle**, update it instead of creating, and link it from the pages that use it
   (§7.1). The lint refuses two digests of one source in two bundles.
3. Create/update `references/<slug>.md` (§6.2): what the source says.
4. Update **every** knowledge page touched (one source often feeds several
   concepts/entities); create the missing ones (tree §7). Inside the bundle, weave the
   links both ways in the page bodies; from one bundle to another, one direction is
   enough (§7.1).
5. Log entry + `tools/commit.sh "wiki(<b>): ingest — <source title>" "<actor>"`.

### B. `update` — the knowledge evolves

1. Reread the page AND its recent entries in `log.md` (another agent may have just
   touched it: `git log --oneline -5 -- <file>`).
2. Edit the body (state of knowledge, not a changelog), update `generated.at`, `status`,
   `stale_after`; add the source to `sources` if new. If the content changes
   significantly, **remove `verified`** (the verification no longer applies).
3. Log + commit.

### C. `merge` — absorb a duplicate

1. Choose the surviving page (the better named/linked one). Merge the content and the
   `sources` (union, no duplicate URL).
2. Turn the absorbed page into a tombstone: `status: deprecated`, body reduced to
   `Merged into [X](/…/x.md).` — or delete it if it was never linked.
3. Redirect every inbound link:
   `grep -rl "<absorbed-path>" bundles/<b>/ | xargs sed -i 's|<absorbed-path>|<surviving-path>|g'`
   then reread the diff. Links from other bundles end with `<b>/<absorbed-path>`: find
   them with `grep -rl "<b><absorbed-path>" bundles/`.
4. Log (`Merge`) + commit.

### D. `deprecate` — outdated knowledge kept for the record

`status: deprecated`, add at the top of the body a line explaining why and what to turn
to instead. Do not delete (git history does not replace readability). Log + commit.

### E. `query` — wiki-first protocol (read)

1. Search (§11) before answering any knowledge question.
2. Found → answer **citing the wiki files** (paths). Flag an `EXPIRED` or `CONTESTED`
   page in the answer. `deprecated` pages do not show (`--deprecated` for history). Under
   the results, `Linked pages in other bundles` gives at most four pages of other
   bundles, linked in either direction with the first three: open them when the question
   goes beyond one bundle, and cite every path you used.
3. `WEAK MATCH` or `NOT COVERED` → rephrase once, then answer through normal research
   **saying that the wiki does not cover the subject**, and run the §7 tree: if the
   knowledge produced deserves it, it enters the wiki (operation A or B).
4. **Gaps can record themselves.** With the owner's consent, every search leaves a line in
   a journal private to the machine (query, agent, best page, coverage; 90 days, never in
   the repository). Creating its directory turns it on:
   `mkdir -p ~/.local/state/llm-wiki/<clone name>`. The weekly report draws from it the
   subjects searched without an answer and the expired pages that were really consulted.
   A `Query-miss` log entry (§9) is optional: use it for a gap someone intends to fill,
   or when the journal is off.

### F. `lint` — maintenance

- **Structural, tooled** (`python3 tools/lint.py`): minimal OKF conformance, broken
  links, stale indexes, wild bundle, publishability scan, one digest per source,
  **computed freshness signals** (informational, never blocking): passed `stale_after`,
  freshness lag (a page whose `generated.at` trails by more than ~90 days behind the most
  recent `last_modified` of its own `sources`), pages longer than ~200 lines (split
  candidates — "one subject = one file") and source digests over 64 KiB (§6.2). Run by
  `commit.sh`, the pre-commit hook and CI — an agent may run it at any time.
- **Mechanical triage** (`tools/triage.py --apply`, actor `process:triage`, run by the
  weekly maintenance): promotes drafts with nothing against them and removes pointless
  expiry dates, by the two rules of §5. Without `--apply` it only reports. It never
  touches syntheses.
- **Semantic, weekly** (a maintenance agent, actor `process:lint-weekly`): passed
  `stale_after`, **first on the pages that were consulted** according to the search
  journal (re-verify → update + new date, or `deprecated`) — an expired page nobody reads
  costs nothing, the search flags it; freshness lags; drafts the triage did not promote
  (report them by reason, not page by page); **behind syntheses** (the lint flags them):
  reread the synthesis against its covered pages, update it and refresh `generated.at` —
  never just push the date forward; **`routing_review` pages** (the lint lists them with
  their age): re-judge each against the current inventory — if a
  bundle now claims it, propose the move; if ≥ 3 pages point at the same candidate
  bundle, **open a §10 proposal**; if the attachment has become natural, propose removing
  the marker; otherwise do nothing and say so; **`contested` pages** (§5) — resolve by
  rotation, at most one per bundle per week: (a) reread the contradicting sources
  **and their dates**; (b) three outcomes are possible — **reconcile** (the page
  states each claim's conditions of validity: "X holds for A, Y for B"), **settle by
  evidence** (one source is superseded → ingest the newer one, §8.A, and update the
  page), or **escalate to the owner** (a contradiction of values or judgment, not of
  fact — the owner alone arbitrates); (c) remove `contested` and log an `Update`
  entry saying how it was resolved ("contested resolved: <how>"); (d) a page made
  obsolete in the process is `deprecate`d. A `contested` older than ~60 days is
  escalated by name in the weekly report. Then: pages longer than ~200 lines: propose
  splitting; presumed duplicates
  (propose a `merge`, **never an automatic merge**), contradictions (rotating review of
  a tag cluster, every other week a theme **present in several bundles**); **unlinked
  neighbours** of the pages written this week (`tools/search.py --near`, three links at
  most); stale `verified` (`generated.at` much later → remove `verified`),
  orphan pages (link them or flag them); **unfinished sessions**
  (`tools/session.sh --list`) and non-empty `git status --porcelain`: settle or document
  (WIP rule, §8 preamble). At the end of the report, a **metrics block**
  (produced by `tools/metrics.py` from the `log.md`s and the search journal): this week's
  actions per bundle, the week's searches and the subjects left without an answer, pages
  per bundle, dead weight (pages that no log entry names **and** no other page links to).
  Report to the owner + log (`Lint`).

## 9. Logging and provenance

**`log.md`** (per bundle, append-only, most recent first, OKF format):

```markdown
# Log

## 2026-01-15
* **Ingest**: [Source title](references/slug.md) — one-line summary. (<agent>/<model>)
* **Update**: [Page](concepts/page.md) — what changed and why. (<agent>/<model>)
```

Actions: `Creation`, `Ingest`, `Update`, `Merge`, `Deprecation`, `Lint`, `Query-miss`
(optional, one line, only when a §8.E wiki search found nothing:
`* **Query-miss**: "<term>" — no coverage (<actor>)`). An existing entry is never
edited; add under today's date (create the section if needed).

**Commits**: message `wiki(<bundle>): <action> — <object>` + trailer
`Acting-Agent: <actor>`. The frontmatter carries business provenance (`generated`,
`verified`, `sources`); the commit carries technical provenance.

**Actor convention** (OKF §7): human `human:<id>` (the owner: ask for their id the first
time, do not write it in the bundles) · agent `<agent>/<model>` (e.g.
`claude-code/<model>`, `hermes/<model>`, `claude-ai/<model>`) · process `process:<id>`
(e.g. `process:lint-weekly`). Actors appear in frontmatter, log and commits — this is
publishability-compatible (no personal names).

## 10. New bundle — mandatory validation

**An agent NEVER creates `bundles/<new>/`. It proposes; the owner decides.**

1. **Criteria** (all required): outside the scope of every bundle of the §3 inventory ·
   a cohesive theme of its own with a potential of ≥ ~10 pages · a durable need (a
   one-off project is not a bundle).
2. **Self-test, before writing**: (a) do the three criteria of point 1 still hold once
   the proposal is phrased — a comfort aggregate to "make pay off" disparate pages is
   not a bundle; (b) **no equivalent proposal is already waiting** in `proposals/` — if
   one is, update the existing proposal instead of filing a second one; (c) the proposed
   scope does not overlap the out-of-scope of an existing inventory bundle.
   **Proposal**: write `proposals/YYYY-MM-DD-<slug>.md` (§6.4), commit, then **notify
   the owner**: in the conversation if present, otherwise through the agent's messaging
   channel, or by PR for a remote agent.
3. **Validation**: only an explicit "yes" from the owner. **Silence means no.** While
   waiting: the closest existing bundle (flagged) or nothing.
4. **Creation after validation**: the owner runs `tools/new-bundle.sh <name>` (or by
   hand: §4 skeleton + **the §3 inventory row** — the inventory is authoritative, the
   lint refuses any non-inventoried directory) and the proposal is moved to
   `proposals/validated/` (`proposals/refused/` if the owner says no), never into the
   bundle, where it would be indexed as knowledge.
5. **Relocation sweep (mandatory, same commit or the next)**: review **all** pages
   carrying `routing_review` (the lint lists them) and those the new scope could claim.
   Each is either moved (traced `merge`/move operation: new path, inbound links
   redirected, `routing_review` removed, log entry in **both** bundles), or kept with an
   updated `routing_review.reason` explaining why it stays. A bundle created without
   this sweep leaves the wiki in the exact state that motivated its creation.
6. **Bundle split — when a bundle holds two subjects.** Size alone is not a reason: the
   search ranks every page of the wiki together, so a large bundle does not hide its
   pages. Propose a split when the scope sentence of §3 no longer describes the content
   without an "and", or when the search journal shows that the partition gets in the way
   of finding pages. The proposal reuses §6.4
   with one additional mandatory section, `## Split plan`: which sub-directories and
   pages move, what stays, residual overlaps. Arbitration is the owner's — silence
   means no, as everywhere. After validation: `tools/new-bundle.sh <child>` (the owner
   may also choose to rename the parent instead — an owner choice, documented in the
   proposal), then a **migration sweep**, the exact mirror of point 5: every candidate
   page is either moved (traced operation: new path, inbound links redirected —
   cross-bundle links use the `../../<bundle>/…` form —, log entry in **both**
   bundles) or kept with an updated `routing_review.reason`. The inventory rows of
   **both** parent and child are rewritten in the same commit. No script automates
   this: like the relocation sweep, it is a judgment call, not a script.

## 11. Search

**One engine for every agent**: `tools/search.py`, BM25 ranking (SQLite FTS5, Python's
standard library, no service and no index to maintain). Local agents run the script; an
MCP server should import the same code. `raw/`, `log.md` and the generated indexes are
excluded.

```bash
tools/search.py "prove a scheduled job delivered"    # plain words; the 8 best pages
tools/search.py '"exit 218"'                         # an exact phrase, in quotes
tools/search.py --bundle <b> -n 5 "webhook signature"
tools/search.py --json "log replication"             # for a script
tools/search.py --near bundles/<b>/concepts/<p>.md   # neighbours in other bundles (§7.1)
cat bundles/<b>/index.md                             # full map of a bundle, to route a creation
grep -rin "<pattern>" bundles/<b>/ --exclude-dir=raw # every occurrence of a precise pattern
```

It is not a regular expression: words are stemmed and combined, order does not matter. A
search always returns the closest pages; the mention `WEAK MATCH` is what says that the
subject is probably not covered.

**Two ways to relate bundles, not to be confused.** When reading, only the links written
by an agent come up: "the best page of every other bundle" was tried upstream and was
mostly noise. When writing, the proximity computation proposes and the agent judges.

`tests/measure-search.py` measures the ranking on a set of reference questions
(`tests/search-gold.json`, empty at first: fill it with real questions about your pages).
Run it after any change to the engine. The constants at the top of `tools/search.py` were
tuned on a corpus of about 400 pages; adjust them on yours. A vector search or an external
engine is only justified if this measure drops, on the owner's decision.

## 12. What an agent NEVER does

1. Modify or delete a file of `raw/` after ingestion.
2. Edit an `index.md` by hand (they are generated).
3. Commit without lint: on the host machine, bypassing `tools/commit.sh`; remotely, by
   writing on `main` instead of opening a pull request (§8). Push the wiki to the
   template it was cloned from.
4. Create a directory under `bundles/` without the validated inventory row (§10).
5. Rewrite or delete an entry of `log.md`.
6. Write personal data or a secret, at any audience; or an instance identifier or a URL
   that the declared audience may not see (§2) — the wiki is deemed releasable to it.
7. Set `verified` without real verification, or `human:` without the owner's explicit
   instruction.
8. Write into the owner's private systems (second brain, memory, config) during a wiki
   operation — and conversely, copy their content to the wiki without going through the
   §7 tree.
9. Touch the private denylist, cite it or commit it.
10. Modify this charter without the owner's request or approval (a charter commit is
    always reported).
11. Create a page in `syntheses/` without the owner's explicit "yes", or derive a
    synthesis from another synthesis (§6.5). **Silence means no**, as for a bundle.
12. Commit a binary under `bundles/` — ingest it instead (§13.5) so the repository
    stays text-only.

## 13. Engineering knowledge conventions

This section adapts the wiki to **following a software project under complex system
constraints**: heavy code, extensive system documentation (Word, PDF), software test
processes. It is enabled by default; Annex A explains how to remove it for a purely
generic knowledge wiki. Everything below rides on the general rules — the §7 tree, §2
releasability, §8 operations and §12 prohibitions all apply unchanged to engineering
knowledge.

### 13.1 Additional page types

- **`Decision`** — an architecture decision in the ADR sense (Nygard 2011): context,
  choice, consequences. The most durable, least-findable knowledge in a project:
  "why is it like this" is rarely written anywhere else. Template §6.6.
- **`Constraint`** — a hard limit that bounds the system: platform limit, standard,
  quota, correctness invariant, deployment boundary. Agents re-derive constraints
  wrongly more often than anything else; writing them down is the point. Template §6.7.

Deliberately **not** types: a *component* is a `Tool`/`Service`/`Concept` page tied
to the rest with `applies_to`; an *interface* is a `Concept` with `code_refs` pointing
at its definition file (a dedicated type would push toward duplicating signatures —
the exact anti-pattern of §13.6); *test procedure* is a `Playbook`. Decision and
Constraint pages live in `concepts/`; a bundle may declare a `decisions/`
sub-directory (§4) at the cost of the computed signals, exactly like `playbooks/`.

### 13.2 Additional frontmatter fields

**`code_refs`** — references to code (list; **required on `type: Decision`**,
optional elsewhere):

```yaml
code_refs:
  - repo: https://github.com/<org>/<repo>   # canonical URL, OR a bare slug
    commit: 4d1a0f2c9b8e7f6a5d4c3b2a1908171615141312   # FULL 40-hex sha — never a branch
    path: src/raft.go                       # POSIX-relative, no leading slash
    lines: 120-142                          # optional: "start-end" or "start"
    note: leader append loop                # optional, one clause
```

Rules: `repo` is a URL the audience can open, or a **bare slug** for a local repository
without a forge (the wiki and the code repositories are deliberately decoupled — see §13.6);
`commit` is always the full sha because abbreviations become ambiguous over time;
a page carrying `code_refs` **must** carry `stale_after` — a pinned commit IS a
version, there is no separate version field (§13.6). The lint checks the sha shape,
the path shape (`..` and leading slashes rejected), `lines` consistency, and the
`stale_after` coupling; it does not (no network) check that the commit exists.

**`applies_to`** — the system areas a piece of knowledge is about (list of
bundle-relative paths, optional, recommended on Decision/Constraint):

```yaml
applies_to:
  - /entities/raft-library.md
  - /concepts/consensus-layer.md
```

Same path grammar as `covers`, different contract: `covers` declares a **derivation**
(syntheses only, freshness-coupled, body-linked); `applies_to` is a plain "this is
about that" link — the lint checks existence, nothing more. There is no `affects`
field: it would be a duplicate.

**`source_file` + `conversion`** — provenance of a document-ingested raw (inseparable
pair; **required** on a raw produced from a binary document, **forbidden** on every
other type):

```yaml
source_file:
  name: system-spec-v3.docx        # basename of the original binary
  sha256: 8f3a9c…                  # sha256 of the ORIGINAL binary — dedup key
  stored_at: "storage:project-docs"  # URL the audience can open, or a storage slug
  size_bytes: 348512               # optional
conversion:
  tool: "pandoc 3.1"               # converter + version
  date: 2026-10-13
```

`source_file.sha256` hashes the **binary** — the document-level dedup key (§6.3);
`content_sha256` keeps hashing the **converted body**. Both are required on a
document raw. The same `source_file.sha256` under **two different dates** is a lint
error (re-ingestion); same-date duplicates are the chapters of one split ingestion
(§13.5) and are fine.

### 13.3 What the wiki never captures (engineering edition)

| Does not go here | Where it lives | What the wiki keeps |
|---|---|---|
| Test campaign results (runs, coverage per run, flakiness per run, benchmarks per run) | the CI / capture system | the durable reading: a threshold as a `Constraint`, a failure lesson, a reproduction `Playbook` |
| The production code itself | its own repository | the reference: pinned `code_refs` |
| Transient bugs | the tracker | a recurring pattern → `Concept`/lesson page; otherwise nothing |
| Runtime logs and metrics | the system's telemetry | the invariants and thresholds they reveal |

### 13.4 Test knowledge — what goes where

| The knowledge is… | It goes to… |
|---|---|
| *How* to run/verify a test, reproduce an environment, a flaky condition | `Playbook` |
| What the system must impose on itself (threshold, invariant, supported matrix) | `Constraint` |
| Why a testing choice was made (strategy, harness, fixtures design) | `Decision` |
| A lesson from a failure (blind spot of a test, trap of an environment) | a *Failure lessons* section on the page concerned — never a new type |

Campaign **results** stay out entirely (§13.3): a result is an action-system state,
not knowledge — the filter of §7, step 1, rejects it (not durable past the next run).

### 13.5 Ingesting binary documents (DOCX, PDF, EPUB…)

1. **Hash before anything**: `sha256sum <file>` — compare against existing
   `source_file.sha256` (§6.3). Identical → stop (at most refresh the reference's
   `last_modified`); different → proceed to a new dated raw.
2. **Convert**: `.docx` → `pandoc -f docx -t gfm --wrap=none`; `.pdf` →
   `pdftotext -layout -enc UTF-8`. The body lands **unretouched** — the conversion
   is declared in `conversion.tool`, honesty lives in the header. `tools/ingest-doc.sh`
   automates steps 1–5.
3. **Split large documents** chapter by chapter (cut on level-1 headings): one dated
   raw per chapter, each carrying the same `source_file` block, its own
   `content_sha256` and a chapter slug.
4. **Assemble** the raw header §6.3 (with `source_file`/`conversion`), then run the
   usual §8.A continuation: reference digest, knowledge pages, links, log, commit.
5. The binary itself **stays out of the repository** — its location is `stored_at`.
   git-lfs remains an owner-decided exception (§4).

### 13.6 Citing code — reference, never duplicate

1. The wiki **never duplicates production code**. It references (repo, commit, path,
   lines) and captures what the code cannot say about itself: why, trade-offs,
   traps, non-obvious invariants.
2. The wiki and the code repositories are **decoupled**: the code usually lives in a
   local repository, most often without a forge. The durable identifier is the
   full commit sha — resolvable with local git (`git -C <path> show <sha>:<path>`)
   for as long as the repository lives. No forge is required.
3. Snippets in page bodies are **pedagogical examples**: short, generic, explicitly
   illustrative, subject to §2 — never copies of production code.
4. **Never fabricate a `code_ref`** — a sha you have not seen does not get written
   (same standard as URLs: a fabricated reference poisons the corpus).
5. Re-pointing a `code_ref` (new sha) **is** a re-verification: the update touches
   both the ref and the page body, and resets `stale_after`.
6. Drift tracking: when the code moves, re-verify from the pinned sha with local git
   (`git log <path> <sha>..`), never by re-reading everything.

### 13.7 Mapping a large codebase (methodology)

Agents routinely fail at "ingesting a big repository" by trying to read it. The wiki
**never ingests a repository**: it does not map the code (an architecture dump rots
with the next commit, and the repository already carries it) — it captures the
non-obvious. Tiers, in order:

1. **Orient without reading**: README and docs first; `git ls-tree -r --name-only`
   (paginated) for the shape; `git tag` for versions; file churn —
   `git log --format= --name-only | sort | uniq -c | sort -rn | head` — the
   most-touched files concentrate the pain, and the pain concentrates the knowledge.
2. **Read the history, not the code**: `git log` of the hot zones; `git log -S
   "<symbol>"` to find when an invariant appeared. The git history is a primary
   source of the `observation:` kind.
3. **Tests as specification**: each non-obvious invariant a test encodes is a
   `Constraint` candidate.
4. **Extract through the §7 filter**: most of the code yields NOTHING (trivial, or
   findable in 10 s in the repository — the repository is the source of record).
5. **Pin while reading**: every `code_refs` entry is written with the current sha
   plus `stale_after`.

Coverage is **bottom-up by default** — from the pains, fixes and decisions actually
encountered. A top-down architectural view only ever arrives as a synthesis, under
the §6.5 regime (≥ 5 pages, owner-approved), never as a first move. Named
anti-patterns: dumping the directory tree into a page; ingesting the changelog;
"reading everything first".

### 13.8 Attacking a large document base (methodology)

Never ingest a document fund wholesale. Order of operations:

1. **Inventory first**: titles, dates, versions, and the sha256 of every binary —
   a table of `source_file` hashes before any conversion.
2. **Filter per chapter, not per document** (§7 tree): in a system document,
   requirements → `Constraint` candidates; recorded decisions → `Decision`;
   environment descriptions → `Constraint`; procedures → `Playbook`. Most chapters
   yield nothing.
3. **Prioritize by pain**: the most-cited, most-requested documents first.
4. Convert one chapter-excerpt first, get the owner's read on the result, **then**
   run the series (§13.5 for the mechanics).

## Annex A — Removing the engineering profile

The profile is active as long as §13 is in the charter. Removing it (to get a purely
generic knowledge wiki) is **one commit** that:

1. deletes §13 and this annex;
2. removes `code_refs`, `applies_to`, `source_file` and `conversion` from
   `schemas/frontmatter-page.schema.json`, `templates/`, and the lint's engineering
   checks — **in the same commit** (triple-lock rule, §5);
3. removes `Decision` and `Constraint` from the `type` enum (same commit);
4. keeps existing pages as-is: fields the lint no longer checks are simply ignored
   (`additionalProperties: true`) — there is no forced migration;
5. restores or leaves the demonstrative bundle at the owner's judgment.

The header's audience line and the general rules (§2, §4's binaries-excluded rule,
§12.12) survive the removal: they are general, not engineering-specific.
