"""Refresh the catalogue review files from the current checked-in seeds."""

import json
import re

from seed_mobile import ROOT, package


def export():
    nodes = package()["nodes"]
    parents = {node["id"]: node["name"] for node in nodes}
    appendix = (ROOT / "PLAN.md").read_text(encoding="utf-8-sig").split("## Appendix A.", 1)[1]
    roadmap = re.findall(r"`([A-Z]+\.[A-Z0-9]+)`", appendix.split("## Appendix B.", 1)[0])
    rank = {key: i for i, key in enumerate(roadmap)}
    tasks = []
    for node in nodes:
        if node["kind"] != "subpattern":
            continue
        tasks.append({
            "id": node["id"], "name": node["name"], "definition": node["definition"],
            "parent": node["parent_id"], "parent_name": parents[node["parent_id"]],
            "tier": node["tier"], "track": node["track"], "traps": node["traps"],
            "examples": node["canonical"],
            "missing_trap": not any(trap.strip() for trap in node["traps"]),
            "missing_verified_examples": max(0, 3 - sum(item["verified"] for item in node["canonical"])),
        })
    tasks.sort(key=lambda row: (row["track"] != "core", row["tier"] > 3,
                               rank.get(row["parent"], len(rank)), row["tier"]))
    groups = {
        "taxonomy-content-gaps.json": [row for row in tasks if row["missing_trap"] or row["missing_verified_examples"]],
        "sliding-window-review.json": [row for row in tasks if row["parent"] == "ARR.SW"],
    }
    for filename, rows in groups.items():
        result = {
            "review_instructions": [
                "Keep each id and parent unchanged.",
                "Add a precise failure case or misleading cue to traps.",
                "Use verified=false for examples recalled from memory and null when title or URL is unknown.",
            ],
            "counts": {
                "nodes": len(rows),
                "core_tier_1_to_3": sum(row["track"] == "core" and row["tier"] <= 3 for row in rows),
                "nodes_missing_a_trap": sum(row["missing_trap"] for row in rows),
                "nodes_missing_verified_examples": sum(row["missing_verified_examples"] > 0 for row in rows),
            },
            "nodes": rows,
        }
        (ROOT / "docs" / "research" / filename).write_text(
            json.dumps(result, indent=2, ensure_ascii=False) + "\n", encoding="utf-8",
        )


if __name__ == "__main__":
    export()
