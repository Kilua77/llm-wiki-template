#!/usr/bin/env python3
"""Measure tools/search.py on YOUR wiki, against a set of reference questions.

    python3 tests/measure-search.py [-v] [--gold tests/search-gold.json]

Run it after any change to the engine or its constants (CHARTE §11). It fails when
fewer than 80 % of the covered questions rank an accepted page in the top three,
when fewer than 80 % of the absent topics are flagged weak, or when an expected
linked page shows neither in the results nor under them. Once writers have made ten links between bundles, it
also checks that --near finds at least 70 % of them.

The shipped set is empty: only questions about your own pages mean anything.
"""
import argparse
import json
import re
import sys
import time
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parent / "tools"))
import search  # noqa: E402

MIN_PAIRS = 10  # below this many links, a share of them says nothing


def slug(path: str) -> str:
    return path.rsplit("/", 1)[1][:-3]


ap = argparse.ArgumentParser(description="Measure the ranked search on reference questions.")
ap.add_argument("--gold", type=Path, default=HERE / "search-gold.json")
ap.add_argument("-v", action="store_true", help="one line per question")
args = ap.parse_args()
gold = json.loads(args.gold.read_text(encoding="utf-8"))
covered, absent, linked = gold["covered"], gold["absent"], gold["linked"]
if not covered and not absent:
    print(f"{args.gold}: no questions yet. Add some from your search journal, then run this again.")
    sys.exit(0)

t0 = time.time()
pages = search.load_tree()
index = search.Index(pages)
built = time.time() - t0
slugs = {slug(p) for p in index.ids}

top1 = top3 = false_weak = 0
for item in covered:
    gone = [p for p in item["pages"] if p not in slugs]
    if gone:
        print(f"gold set out of date: {gone} no longer exist(s)")
    res = index.search(item["q"])
    names = [slug(m["path"]) for m in res["results"]]
    rank = next((i for i, n in enumerate(names, 1) if n in item["pages"]), None)
    top1 += rank == 1
    top3 += bool(rank and rank <= 3)
    false_weak += res["weak"]
    if args.v:
        print(f"rank={rank} cov={res['coverage']:.2f}{' WEAK' if res['weak'] else ''}  {item['q']}")

flagged = noise = 0
for q in absent:
    res = index.search(q)
    flagged += res["weak"]
    noise += bool(res["linked"])
    if args.v:
        print(f"absent cov={res['coverage']:.2f}{' WEAK' if res['weak'] else ' (not flagged)'}  {q}")

shown = 0
for item in linked:
    res = index.search(item["q"])  # on a small wiki the page may rank by itself
    names = [slug(m["path"]) for m in res["results"] + res["linked"]]
    shown += item["page"] in names
    if args.v or item["page"] not in names:
        print(f"linked {'ok' if item['page'] in names else 'MISSING'}  {item['q']}: {names}")

# --near against the links writers made, on pages stripped of those links: the
# title of a linked page would otherwise give the answer away.
pairs = {tuple(sorted((a, b))) for a, others in index.links.items() for b in others
         if "/references/" not in a + b}
bare = search.Index([(p, re.sub(r"\[[^\]]*\]\([^)\s]+\.md[^)]*\)", "", t)) for p, t in pages])
close = {p: {m["path"] for m in bare.near(p)["close"]} for pair in pairs for p in pair}
found = sum(b in close[a] or a in close[b] for a, b in pairs)

n, k = len(covered), len(absent)
print(f"top1 {top1}/{n} · top3 {top3}/{n} · wrongly weak {false_weak}/{n} · absent flagged {flagged}/{k} "
      f"· {len(index.meta)} pages indexed in {built:.2f}s")
print(f"linked pages shown {shown}/{len(linked)} · shown on absent topics {noise}/{k} "
      f"· --near finds {found}/{len(pairs)} linked pairs")
good = (top3 >= 0.8 * n and flagged >= 0.8 * k and shown == len(linked) and not noise
        and (len(pairs) < MIN_PAIRS or found >= 0.7 * len(pairs)))
sys.exit(0 if good else 1)
