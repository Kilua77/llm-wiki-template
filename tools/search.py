#!/usr/bin/env python3
"""Ranked full-text search over the wiki (CHARTE.md §8.E, §11).

    tools/search.py "who elects the leader"
    tools/search.py --bundle example -n 5 "generated index"
    tools/search.py --json "log replication"
    tools/search.py --near bundles/example/concepts/some-page.md

One engine for every reader: local agents run this script, and an MCP server, if
you build one (docs/guides/MCP-SERVER.md), should import it. Pages are ranked with BM25 (SQLite FTS5, standard library) over
title, file name, description, tags and body. raw/, log.md and index.md are not
indexed. The index is built in memory on each run: there is nothing to refresh.

A search always returns the closest pages, so "nothing found" is a judgement,
not an empty list: when the best page misses most of the query's distinctive
words, the result is flagged WEAK and the topic is probably not covered.

Bundles are related through the links agents write in page bodies (CHARTE §7.1).
Reading follows those links in both directions: pages of another bundle linked
with the top results are listed under them. Writing uses statistics instead:
--near lists the closest pages of other bundles, and the writer decides which
deserve a link. Statistics alone never reach a reader, they are too noisy.

Search journal, off by default: one JSON line per search (query, agent, best page,
coverage) in ~/.local/state/llm-wiki/<clone name>/search.jsonl. It is written only
where that directory exists, so creating the directory is the opt-in. Never
committed; entries older than 90 days are purged. WIKI_STATE_DIR points to another
directory, WIKI_SEARCH_LOG=off disables the journal, WIKI_AGENT names the caller.
"""
from __future__ import annotations

import argparse
import fcntl
import json
import math
import os
import posixpath
import pwd
import re
import sqlite3
import subprocess
import sys
import threading
from datetime import date, datetime, timedelta, timezone
from pathlib import Path

REPO = Path(__file__).resolve().parent.parent
LOG_KEEP_DAYS = 90
DEFAULT_LIMIT = 8
MAX_QUERY = 300
# A result is WEAK when none of the top three pages holds enough of the query's
# idf mass. A word found only in the body counts for half: long pages mention
# many topics they do not cover. Tuned on a production corpus of about 400 pages:
# check it on yours with tests/measure-search.py.
WEAK_COVERAGE = 0.48
BODY_ONLY = 0.5
# Linked pages of other bundles shown under the results: how many, how many of the
# top results are followed, and the share of the best score a page must reach.
LINKED_MAX = 4
LINKED_FROM = 3
LINKED_FLOOR = 0.25
# --near: share of the page's own score below which another page is not "close".
NEAR_FLOOR = 0.2
SKIP_NAMES = {"index.md", "log.md"}
LINK = re.compile(r"\]\(([^)\s]+)\)")
TOKENIZER = "porter unicode61 remove_diacritics 2"
# Column weights: title, slug, description, tags, body.
WEIGHTS = "8.0, 6.0, 4.0, 3.0, 1.0"

STOPWORDS = set(
    "a an and any are as at be been but by can could did do does for from gets had has have "
    "how i if in into is it its me my not of on or our should so than that the their then there "
    "these they this to us was we were what when where which while who why will with without you your".split()
)


def state_dir() -> Path:
    """Private per-wiki state, shared by the main clone and its session worktrees."""
    if os.environ.get("WIKI_STATE_DIR"):
        return Path(os.environ["WIKI_STATE_DIR"])
    git = subprocess.run(["git", "-C", str(REPO), "rev-parse", "--path-format=absolute", "--git-common-dir"],
                         capture_output=True, text=True)
    name = Path(git.stdout.strip()).parent.name if git.returncode == 0 else REPO.name
    # The account's real home, not $HOME: agent runtimes may set a $HOME of their own.
    return Path(pwd.getpwuid(os.getuid()).pw_dir) / ".local/state/llm-wiki" / name


# --- loading ----------------------------------------------------------------

def normalise(text: str) -> str:
    """Make names the tokenizer would destroy searchable (C++20 -> cpp20)."""
    return re.sub(r"\bC#", "csharp", re.sub(r"\bC\+\+", "cpp", text, flags=re.I), flags=re.I)


def split_page(text: str) -> tuple[dict, str]:
    if not text.startswith("---\n"):
        return {}, text
    end = text.find("\n---", 4)
    if end == -1:
        return {}, text
    return parse_head(text[4:end]), text[end + 4:].lstrip("-")


def parse_head(head: str) -> dict:
    """Top-level scalars of the frontmatter; no PyYAML needed (agents run this
    script under interpreters that do not have it)."""
    out: dict[str, str] = {}
    key = None
    for line in head.splitlines():
        m = re.match(r"^([A-Za-z_][\w-]*):[ \t]*(.*)$", line)
        if m:
            key = m.group(1)
            out[key] = m.group(2).strip()
        elif key and line.startswith((" ", "\t")):
            out[key] = (out[key] + " " + line.strip()).strip()
        else:
            key = None
    for k, v in out.items():
        v = re.sub(r"^[>|][+-]?\s+", "", v)
        if len(v) > 1 and v[0] == v[-1] == '"':
            v = v[1:-1].replace('\\"', '"')
        elif len(v) > 1 and v[0] == v[-1] == "'":
            v = v[1:-1].replace("''", "'")
        out[k] = v
    return out


def wanted(path: str) -> bool:
    parts = path.split("/")
    return (path.endswith(".md") and len(parts) >= 3 and parts[0] == "bundles"
            and "raw" not in parts[2:-1] and parts[-1] not in SKIP_NAMES)


def load_tree(repo: Path = REPO) -> list[tuple[str, str]]:
    out = []
    for f in sorted((repo / "bundles").rglob("*.md")):
        rel = f.relative_to(repo).as_posix()
        if wanted(rel):
            out.append((rel, f.read_text(encoding="utf-8", errors="replace")))
    return out


def load_ref(ref: str, repo: Path = REPO) -> list[tuple[str, str]]:
    """Every page as committed on `ref`, through a single cat-file process."""
    ls = subprocess.run(["git", "-C", str(repo), "ls-tree", "-r", "-z", ref, "bundles/"],
                        capture_output=True, check=True, timeout=60).stdout.decode()
    entries = []
    for item in ls.split("\0"):
        if "\t" in item:
            meta, path = item.split("\t", 1)
            if wanted(path):
                entries.append((path, meta.split()[2]))
    raw = subprocess.run(["git", "-C", str(repo), "cat-file", "--batch"],
                         input="".join(f"{sha}\n" for _, sha in entries).encode(),
                         capture_output=True, check=True, timeout=60).stdout
    out, pos = [], 0
    for path, _ in entries:
        eol = raw.index(b"\n", pos)
        size = int(raw[pos:eol].split()[2])
        out.append((path, raw[eol + 1:eol + 1 + size].decode("utf-8", "replace")))
        pos = eol + 1 + size + 1
    return out


def sections(body: str) -> list[tuple[str, str]]:
    """(heading, text) pairs; headings inside code fences are ignored."""
    out, heading, buf, fence = [], "", [], False
    for line in body.splitlines():
        if line.lstrip().startswith(("```", "~~~")):
            fence = not fence
        m = None if fence else re.match(r"^#{1,4}\s+(.+?)\s*#*$", line)
        if m:
            if any(x.strip() for x in buf):
                out.append((heading, "\n".join(buf)))
            heading, buf = m.group(1), []
        elif not re.match(r"^\[\^[^\]]+\]:", line):
            buf.append(line)
    if any(x.strip() for x in buf):
        out.append((heading, "\n".join(buf)))
    return out


def link_targets(path: str, body: str):
    """Repository paths of the pages a body links to (CHARTE §4 link forms)."""
    bundle_root = "/".join(path.split("/")[:2])
    for target in LINK.findall(body):
        clean = target.split("#")[0]
        if "://" not in clean and clean.endswith(".md"):
            base = bundle_root if clean.startswith("/") else posixpath.dirname(path)
            yield posixpath.normpath(posixpath.join(base, clean.lstrip("/")))


# --- index ------------------------------------------------------------------

class Index:
    def __init__(self, pages: list[tuple[str, str]]):
        self._lock = threading.Lock()
        self.db = sqlite3.connect(":memory:", check_same_thread=False)
        self.db.execute(f"create virtual table p using fts5(title, slug, description, tags, body, "
                        f"tokenize='{TOKENIZER}')")
        self.db.execute(f"create virtual table s using fts5(page unindexed, heading, text, "
                        f"tokenize='{TOKENIZER}')")
        self.meta: dict[int, dict] = {}
        self.near_query: dict[int, str] = {}
        outbound: dict[str, set[str]] = {}
        for i, (path, text) in enumerate(pages, 1):
            head, body = split_page(text)
            name = path.rsplit("/", 1)[1][:-3]
            self.meta[i] = {
                "path": path, "bundle": path.split("/")[1],
                "title": head.get("title") or name, "description": head.get("description", ""),
                "status": head.get("status", ""), "stale_after": head.get("stale_after", "")[:10],
                "contested": head.get("contested", "").lower() not in ("", "false", "null"),
            }
            m = self.meta[i]
            self.db.execute("insert into p(rowid,title,slug,description,tags,body) values(?,?,?,?,?,?)",
                            (i, normalise(m["title"]), name.replace("-", " "), normalise(m["description"]),
                             head.get("tags", "").strip("[]"), normalise(body)))
            self.db.executemany("insert into s(page,heading,text) values(?,?,?)",
                                [(i, normalise(h), normalise(t)) for h, t in sections(body)])
            self.near_query[i] = f"{m['title']} {m['description']} {head.get('tags', '').strip('[]')}"
            outbound[path] = set(link_targets(path, body))
        self.ids = {m["path"]: i for i, m in self.meta.items()}
        # Links between bundles, followed both ways: one written link is enough.
        self.links: dict[str, set[str]] = {}
        for path, targets in outbound.items():
            for other in targets:
                if other in self.ids and other.split("/")[1] != path.split("/")[1]:
                    self.links.setdefault(path, set()).add(other)
                    self.links.setdefault(other, set()).add(path)
        self.bundles = sorted({m["bundle"] for m in self.meta.values()})

    def _docs(self, term: str) -> set[int]:
        return {r[0] for r in self.db.execute("select rowid from p where p match ?", (term,))}

    def search(self, query: str, bundle: str | None = None, limit: int = DEFAULT_LIMIT,
               include_deprecated: bool = False, today: date | None = None) -> dict:
        terms = parse_query(query)
        result = {"query": query, "bundle": bundle, "weak": True, "coverage": 0.0,
                  "missing": [], "results": [], "linked": []}
        if not terms:
            return result
        today = today or date.today()
        with self._lock:
            docs = {t: self._docs(t) for t in terms}
            known = [t for t in terms if docs[t]]
            result["missing"] = [t.strip('"') for t in terms if not docs[t]]
            if not known:
                return result
            match = " OR ".join(known)
            score = self._scores(match)
            hits = []
            for rid in score:
                m = self.meta[rid]
                if bundle and m["bundle"] != bundle:
                    continue
                if m["status"] == "deprecated" and not include_deprecated:
                    continue
                hits.append(rid)
                if len(hits) >= limit:
                    break
            if not hits:
                return result
            n = len(self.meta)
            idf = {t: math.log(1 + n / (1 + len(docs[t]))) for t in terms}
            total = sum(idf.values())
            strong = {t: self._docs("{title slug description tags} : " + t) for t in known}
            result["coverage"] = round(max(
                sum(idf[t] * (1.0 if r in strong[t] else BODY_ONLY) for t in known if r in docs[t])
                for r in hits[:3]) / total, 2)
            result["weak"] = result["coverage"] < WEAK_COVERAGE
            for rid in hits:
                m = dict(self.meta[rid])
                m["expired"] = bool(m["stale_after"]) and m["stale_after"] < today.isoformat()
                best = self.db.execute(
                    "select heading, snippet(s, 2, '', '', ' … ', 24) from s "
                    "where s match ? and page = ? order by bm25(s, 0, 2.0, 1.0) limit 1",
                    (match, rid)).fetchone()
                m["section"], m["snippet"] = (best[0], " ".join(best[1].split())) if best else ("", "")
                result["results"].append(m)
        if not result["weak"]:
            result["linked"] = self._linked_with(hits, score)
        return result

    def _scores(self, match: str) -> dict[int, float]:
        """Every matching page, best first; higher is better."""
        return {rid: -s for rid, s in self.db.execute(
            f"select rowid, bm25(p, {WEIGHTS}) as s from p where p match ? order by s", (match,))}

    def _linked_with(self, hits: list[int], score: dict[int, float]) -> list[dict]:
        """Pages of other bundles linked with the first results and on the same topic."""
        found: dict[int, int] = {}
        for rank, rid in enumerate(hits[:LINKED_FROM], 1):
            for path in self.links.get(self.meta[rid]["path"], ()):
                other = self.ids[path]
                if (other not in hits and self.meta[other]["status"] != "deprecated"
                        and score.get(other, 0) >= LINKED_FLOOR * score[hits[0]]):
                    found.setdefault(other, rank)
        best = sorted(found, key=lambda r: (-score[r], r))[:LINKED_MAX]
        return [{**self.meta[r], "linked_with": found[r]} for r in best]

    def linked(self, path: str) -> list[dict]:
        """Pages of other bundles linked with this one, in either direction."""
        pages = (self.meta[self.ids[p]] for p in sorted(self.links.get(path, ())))
        return [m for m in pages if m["status"] != "deprecated"]

    def near(self, path: str, limit: int = 5) -> dict:
        """For a writer: pages of other bundles already linked with this one, and
        the closest ones that are not. Source digests are never suggested."""
        rid = self.ids[path]
        terms = parse_query(self.near_query[rid], cap=None)
        close = []
        with self._lock:
            score = self._scores(" OR ".join(terms)) if terms else {}
        for other, s in score.items():
            m = self.meta[other]
            if s < NEAR_FLOOR * score.get(rid, 0) or len(close) >= limit:
                break
            if (m["bundle"] != self.meta[rid]["bundle"] and m["status"] != "deprecated"
                    and "/references/" not in m["path"] and m["path"] not in self.links.get(path, ())):
                close.append(m)
        return {"path": path, "linked": self.linked(path), "close": close}


def parse_query(query: str, cap: int | None = MAX_QUERY) -> list[str]:
    """FTS5 string literals: quoted phrases stay whole, other words are OR-ed.

    Regex-style input from older instructions ("flock|lock inheritance") degrades
    to its words, so it keeps working."""
    text = normalise(query[:cap]).lower()
    phrases = [p for p in re.findall(r'"([^"]+)"', text) if re.search(r"\w", p)]
    words = re.findall(r"\w+", re.sub(r'"[^"]*"', " ", text))
    content = [w for w in words if w not in STOPWORDS and (len(w) > 1 or w.isdigit())]
    return [f'"{t}"' for t in dict.fromkeys(phrases + (content or ([] if phrases else words)))]


# --- output -----------------------------------------------------------------

def render(res: dict) -> str:
    rows = res["results"]
    where = f" in bundle {res['bundle']}" if res["bundle"] else ""
    if not rows:
        return f"NOT COVERED: nothing in the wiki matches {res['query']!r}{where}."
    out = []
    if res["weak"]:
        miss = f" (absent from the wiki: {', '.join(res['missing'])})" if res["missing"] else ""
        out.append(f"WEAK MATCH for {res['query']!r}{where}: probably not covered{miss}. Closest pages:")
    else:
        out.append(f"{len(rows)} page(s) for {res['query']!r}{where}, best first:")
    for i, m in enumerate(rows, 1):
        flags = [m["status"] or "?"]
        if m["expired"]:
            flags.append(f"EXPIRED {m['stale_after']}: re-verify before relying on it")
        if m["contested"]:
            flags.append("CONTESTED")
        out.append(f"{i}. {m['path']} — {m['title']} [{', '.join(flags)}]")
        if m["description"]:
            d = m["description"]
            out.append(f"   {d[:220]}{'…' if len(d) > 220 else ''}")
        if m["snippet"]:
            out.append(f"   § {m['section'] or 'summary'}: {m['snippet']}")
    if res["linked"]:
        out.append("Linked pages in other bundles:")
        out += [f"- {m['path']} — {m['title']} (linked with {m['linked_with']})" for m in res["linked"]]
    return "\n".join(out)


def render_near(res: dict) -> str:
    out = [f"Pages of other bundles near {res['path']}:"]
    out += [f"  linked  {m['path']} — {m['title']}" for m in res["linked"]]
    out += [f"  close   {m['path']} — {m['title']}" for m in res["close"]]
    if len(out) == 1:
        return out[0] + " none."
    if res["close"]:
        out.append("  Link a close page only if it helps the reader; one direction is enough (CHARTE §7.1).")
    return "\n".join(out)


# --- journal ----------------------------------------------------------------

def caller() -> str:
    if os.environ.get("WIKI_AGENT"):
        return os.environ["WIKI_AGENT"][:64]
    return "claude-code" if os.environ.get("CLAUDECODE") else "shell"


def journal(res: dict, agent: str, channel: str) -> None:
    """Append one line; never let telemetry break a search."""
    if os.environ.get("WIKI_SEARCH_LOG") == "off":
        return
    state = state_dir()
    if not state.is_dir():
        return
    now = datetime.now(timezone.utc)
    record = {"ts": now.isoformat(timespec="seconds"), "agent": agent, "channel": channel,
              "query": res["query"][:MAX_QUERY], "bundle": res["bundle"], "n": len(res["results"]),
              "weak": res["weak"], "coverage": res["coverage"], "linked": len(res["linked"]),
              "top": res["results"][0]["path"] if res["results"] else None}
    try:
        fd = os.open(state / "search.jsonl", os.O_RDWR | os.O_CREAT | os.O_APPEND, 0o600)
        with os.fdopen(fd, "r+", encoding="utf-8") as fh:
            fcntl.flock(fh, fcntl.LOCK_EX)
            cut = (now - timedelta(days=LOG_KEEP_DAYS)).isoformat(timespec="seconds")
            fh.seek(0)
            first = fh.readline()
            if first and json.loads(first)["ts"] < cut:
                fh.seek(0)
                kept = [ln for ln in fh if json.loads(ln)["ts"] >= cut]
                fh.truncate(0)
                fh.writelines(kept)
            fh.write(json.dumps(record, ensure_ascii=False) + "\n")
    except (OSError, ValueError, KeyError):
        pass


def main() -> int:
    ap = argparse.ArgumentParser(description="Ranked search over the wiki (plain words, English).")
    ap.add_argument("query", nargs="+")
    ap.add_argument("--bundle", help="restrict to one bundle")
    ap.add_argument("-n", type=int, default=DEFAULT_LIMIT, help=f"results (default {DEFAULT_LIMIT})")
    ap.add_argument("--ref", help="search a committed ref (e.g. origin/main) instead of the files on disk")
    ap.add_argument("--deprecated", action="store_true", help="include deprecated pages")
    ap.add_argument("--json", action="store_true")
    ap.add_argument("--near", action="store_true",
                    help="arguments are pages: list the pages of other bundles close to each")
    a = ap.parse_args()
    index = Index(load_ref(a.ref) if a.ref else load_tree())
    if a.near:
        paths = [q if q in index.ids else os.path.relpath(Path(q).resolve(), REPO) for q in a.query]
        for q, path in zip(a.query, paths):
            if path not in index.ids:
                print(f"not a wiki page: {q}", file=sys.stderr)
                return 2
        found = [index.near(p, max(1, min(a.n, 30))) for p in paths]
        print(json.dumps(found, ensure_ascii=False, indent=1) if a.json
              else "\n".join(render_near(r) for r in found))
        return 0
    if a.bundle and a.bundle not in index.bundles:
        print(f"unknown bundle {a.bundle!r}; available: {', '.join(index.bundles)}", file=sys.stderr)
        return 2
    res = index.search(" ".join(a.query), a.bundle, max(1, min(a.n, 30)), a.deprecated)
    journal(res, caller(), "local")
    print(json.dumps(res, ensure_ascii=False, indent=1) if a.json else render(res))
    return 0


if __name__ == "__main__":
    sys.exit(main())
