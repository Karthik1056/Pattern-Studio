"""Validate the reviewed metadata-only sheet snapshots and bundle them."""

import argparse
import json
from pathlib import Path
from urllib.parse import urlparse


ROOT = Path(__file__).resolve().parents[1]
DESTINATION = ROOT / "apps/mobile/assets/sheets.json"
SHEETS = {"neetcode150": 150, "blind75": 75, "cses": 400, "striver_a2z": 448}
FIELDS = {
    "title", "section", "subsection", "order", "source", "source_id",
    "url", "difficulty", "tags", "pattern_ids",
}


def read_sheet_seeds():
    return [json.loads((ROOT / f"data/sheets/{name}.json").read_text("utf-8")) for name in SHEETS]


def reviewed_patterns():
    reviews = json.loads((ROOT / "data/sheets/reviewed_patterns.json").read_text("utf-8"))
    return {(source, number): labels for source, rows in reviews.items() for number, labels in rows.items()}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--check", action="store_true")
    args = parser.parse_args()
    sheets = read_sheet_seeds()
    reviews = reviewed_patterns()
    seen = set()
    mapped = 0
    for (sheet_id, count), sheet in zip(SHEETS.items(), sheets, strict=True):
        rows = sheet["items"]
        if sheet["id"] != sheet_id.replace("_", "-") or len(rows) != count:
            raise SystemExit(f"Unexpected identity or item count in {sheet_id}.")
        if not all(sheet.get(field) for field in ("version", "retrieved_on", "retrieved_from")):
            raise SystemExit(f"Missing provenance in {sheet_id}.")
        if not rows and len(set(sheet.get("sections", []))) != 20:
            raise SystemExit("The Striver structure must have 20 distinct sections.")
        identities = set()
        for order, row in enumerate(rows, 1):
            identity = (row["source"], row["source_id"])
            url = urlparse(row["url"])
            allowed_hosts = {
                "cses": {"cses.fi"},
                "leetcode": {"leetcode.com"},
                "gfg": {"geeksforgeeks.org", "www.geeksforgeeks.org"},
                "takeuforward": {"takeuforward.org", "www.takeuforward.org"},
            }.get(identity[0], set())
            valid_source_id = (
                row["source_id"].isdigit()
                if sheet_id != "striver_a2z"
                else bool(row["source_id"].strip())
            )
            if (
                not set(row) <= FIELDS or row["order"] != order
                or not row["title"].strip() or not row["section"].strip()
                or not valid_source_id or identity in identities
                or url.scheme != "https" or url.hostname not in allowed_hosts
            ):
                raise SystemExit(f"Invalid metadata in {sheet_id}, row {order}.")
            identities.add(identity)
            seen.add(identity)
            labels = reviews.get(identity, row.get("pattern_ids", []))
            if labels:
                row["pattern_ids"] = labels
                mapped += 1
    if extra := reviews.keys() - seen:
        raise SystemExit(f"Reviewed mappings reference unknown problems: {sorted(extra)}")
    asset = json.dumps(sheets, ensure_ascii=False, separators=(",", ":")) + "\n"
    if args.check:
        if DESTINATION.read_text("utf-8") != asset:
            raise SystemExit("Run python scripts/seed_sheets.py to rebuild the Android asset.")
    else:
        DESTINATION.write_text(asset, encoding="utf-8", newline="\n")
    print(f"{len(sheets)} sheets, {sum(SHEETS.values())} items, {mapped} reviewed memberships")


if __name__ == "__main__":
    main()
