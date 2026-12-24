"""Report Addendum v1.1 taxonomy coverage and lint checks."""

import json
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
DATA = ROOT / "data" / "taxonomy"


def main():
    domains = "fnd arr src dp ds gra mat str qry trk".split()
    nodes = [
        node
        for domain in domains
        for node in json.loads((DATA / f"{domain}.json").read_text(encoding="utf-8"))
    ]
    pats = [n for n in nodes if n["kind"] == "pattern"]
    subs = [n for n in nodes if n["kind"] == "subpattern"]
    missing_text = [
        n["id"]
        for n in pats + subs
        if not (n.get("short_title") and n.get("summary") and n.get("explain_md") and n.get("key_insight"))
    ]
    missing_anim = [
        n["id"]
        for n in pats + subs
        if n.get("animation_level") not in {"A", "B", "C"}
    ]
    bad_title = [
        n["id"]
        for n in pats + subs
        if len(n.get("short_title", "")) > 60
    ]
    by_level = {"A": 0, "B": 0, "C": 0}
    for n in pats + subs:
        lvl = n.get("animation_level")
        if lvl in by_level:
            by_level[lvl] += 1

    print(f"Patterns: {len(pats)}, Sub-patterns: {len(subs)}")
    print(f"Text missing: {len(missing_text)}")
    print(f"Animation missing: {len(missing_anim)}")
    print(f"Titles > 60 chars: {len(bad_title)}")
    print(f"Animation levels: A={by_level['A']}, B={by_level['B']}, C={by_level['C']}")
    if missing_text or missing_anim or bad_title:
        raise SystemExit(1)


if __name__ == "__main__":
    main()
