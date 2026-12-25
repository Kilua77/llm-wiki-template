#!/usr/bin/env python3
"""Mechanical triage of drafts and expiry dates (CHARTE.md §5, §8.F).

    tools/triage.py            # report only
    tools/triage.py --apply    # edit the frontmatter and write the log entries

Two rules. The owner approved them once for the whole wiki; a script applies them:
  1. a draft becomes `stable` when nothing in it calls for caution: a public
     source, inline citations, no contradiction, no routing doubt, not a stub.
     An "Open questions" section does not hold a page back: saying what is not
     known is normal in a sound page. To keep a draft, set `contested` or leave a
     TODO in the body. Syntheses are excluded: only the owner promotes them.
  2. `stale_after` stays only on pages that state a dated fact (a version, a
     price, a percentage, a dated figure). Syntheses keep theirs, and so does any
     page with `code_refs`: a pinned commit is a version (CHARTE §13.2).

`generated` is left alone: neither rule changes what the page says.
"""
import re
import sys
from datetime import date
from pathlib import Path

import yaml

REPO = Path(__file__).resolve().parent.parent
LOADER = getattr(yaml, "CSafeLoader", yaml.SafeLoader)
ACTOR = "process:triage"
STUB_CHARS = 800
DATED = re.compile(
    r"\bv?\d+\.\d+(?:\.\d+)?\b|[$€£]\s?\d|\d\s?(?:€|USD|EUR|%)"
    r"|\b(?:as of|currently|latest|to date)\b|\b20\d\d-\d\d", re.I)


def blockers(kind: str, fm: dict, body: str) -> list[str]:
    """Reasons that keep a draft a draft."""
    out = []
    if not any(str((s or {}).get("resource", "")).startswith("http") for s in fm.get("sources") or []):
        out.append("no public source")
    if kind != "references" and "[^" not in body:
        out.append("no inline citation")
    if fm.get("contested"):
        out.append("contested")
    if fm.get("routing_review"):
        out.append("routing under review")
    if "TODO" in body or len(body) < STUB_CHARS:
        out.append("stub")
    return out


def add_log(bundle: str, entry: str) -> None:
    log = REPO / "bundles" / bundle / "log.md"
    text, today = log.read_text(encoding="utf-8"), date.today().isoformat()
    m = re.search(r"^## (.+)\n", text, re.M)
    if m and m.group(1).strip() == today:
        text = text[:m.end()] + entry + "\n" + text[m.end():]
    else:
        at = m.start() if m else len(text)
        text = f"{text[:at]}## {today}\n{entry}\n\n{text[at:]}"
    log.write_text(text, encoding="utf-8")


def main() -> int:
    apply = "--apply" in sys.argv
    done: dict[str, dict[str, list[str]]] = {}
    held: dict[str, list[str]] = {}
    drafts = 0
    for path in sorted((REPO / "bundles").glob("*/*/*.md")):
        bundle, kind = path.parts[-3], path.parts[-2]
        if kind in ("raw", "syntheses") or path.name == "index.md":
            continue
        text = path.read_text(encoding="utf-8")
        end = text.find("\n---", 4)
        if not text.startswith("---\n") or end == -1:
            continue  # the lint reports it
        head, body = text[:end], text[end + 4:]
        fm = yaml.load(head[4:], Loader=LOADER) or {}
        if fm.get("type") == "Synthesis" or fm.get("status") == "deprecated":
            continue
        new = head
        if fm.get("status") == "draft":
            drafts += 1
            why = blockers(kind, fm, body)
            for reason in why:
                held.setdefault(reason, []).append(str(path.relative_to(REPO)))
            if not why:
                new = re.sub(r"^status:.*$", "status: stable", new, count=1, flags=re.M)
                done.setdefault(bundle, {}).setdefault("promoted", []).append(path.stem)
        if fm.get("stale_after") and not fm.get("code_refs") and not DATED.search(body):
            new = re.sub(r"^stale_after:.*\n", "", new, count=1, flags=re.M)
            done.setdefault(bundle, {}).setdefault("expiry removed", []).append(path.stem)
        if apply and new != head:
            path.write_text(new + text[end:], encoding="utf-8")

    promoted = sum(len(d.get("promoted", [])) for d in done.values())
    undated = sum(len(d.get("expiry removed", [])) for d in done.values())
    for bundle, what in sorted(done.items()):
        parts = [f"{len(v)} page(s) {k} ({', '.join(v)})" for k, v in what.items()]
        print(f"{bundle}: " + "; ".join(parts))
        if apply:
            add_log(bundle, f"* **Lint**: mechanical triage — {'; '.join(parts)}. ({ACTOR})")
    print(f"\n{promoted} of {drafts} drafts {'promoted' if apply else 'can be promoted'}, "
          f"{undated} expiry dates {'removed' if apply else 'can be removed'}.")
    print("Drafts kept, by reason (a page may have several):")
    for reason, pages in sorted(held.items(), key=lambda t: -len(t[1])):
        print(f"  {reason}: {len(pages)}")
        if "-v" in sys.argv:
            print("\n".join(f"    {p}" for p in pages))
    return 0


if __name__ == "__main__":
    sys.exit(main())
