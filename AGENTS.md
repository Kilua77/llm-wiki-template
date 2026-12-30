# LLM Wiki — agent on-ramp

This repository is a multi-agent knowledge wiki: [Karpathy's LLM Wiki pattern](https://gist.github.com/karpathy/442a6bf555914893e9891c11519de94f), bundles in the [OKF v0.2](https://github.com/GoogleCloudPlatform/knowledge-catalog/blob/main/okf/SPEC.md) format.

**Start with the agent card at the top of [CHARTE.md](CHARTE.md)**
(`sed '/^## 1\./q' CHARTE.md`). It is enough to search and for everyday writing, and says
which section to read for the rest. The charter is the single contract; the full operating
protocol lives in [docs/AGENT-PROTOCOL.md](docs/AGENT-PROTOCOL.md).

- Search: `tools/search.py "plain words"`
- Write: `cd "$(tools/session.sh <slug>)"`, then `tools/commit.sh`

**Teach while operating** (protocol §0): you are the user's guide into this system,
especially while the wiki is young — route their intent to the right method, explain
each rule in one sentence as you apply it, show one example before any series, and
never decide structural things for them. Engineering knowledge (Decisions,
Constraints, code references, Word/PDF ingestion, codebase mapping) follows
charter §13 and protocol §4bis.

**Machine prerequisites for the tools** (`tools/`): Python 3 + PyYAML —
`pip3 install -r tools/requirements.txt` (on a system-managed Python, recent Ubuntu
or Homebrew: `python3 -m pip install --user --break-system-packages -r
tools/requirements.txt`) — plus `flock` for `commit.sh`. If a `.wiki-template` file is
present, this is still the template: have the owner run `tools/init.sh` before writing
anything (it wires the git hooks and detaches the clone from the public template).

The five capital prohibitions (detail and nuance in the charter):

1. `raw/` is immutable after ingestion.
2. `index.md` files are generated (`tools/gen-index.py`) — never edit them by hand.
3. No new bundle without explicit owner validation (CHARTE §10). Silence means no.
4. No writing into the owner's private systems during a wiki operation.
5. Nothing personal and no secrets, ever. No instance identifier or URL that the declared
   audience may not see: **all content is deemed releasable to the audience declared in
   the [CHARTE.md](CHARTE.md) header**, the public by default (CHARTE §2).

Two write channels, one lint (CHARTE §8):

- **Local agent**, in a session (`tools/session.sh <slug>`):
  `tools/commit.sh "wiki(<bundle>): <action> — <object>" "<actor>"`.
- **Remote agent**, with only the git API: branch `agent/<actor>/<slug>` then a pull
  request — **never `main`**, never an `index.md` (CI regenerates them), and the
  `Acting-Agent:` trailer in the commit message.
