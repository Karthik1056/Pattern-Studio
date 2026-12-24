"""Score 40 independent case predictions without sending case labels to a model."""

import argparse
import json
import statistics
from pathlib import Path

from seed_mobile import ROOT, package


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--prompts", type=Path, help="Export cases without gold labels")
    parser.add_argument("--predictions", type=Path, help="Score JSON predictions")
    args = parser.parse_args()
    cases = json.loads((ROOT / "tests/fixtures/classification/original40.json").read_text(encoding="utf-8"))
    vocabulary = {node["id"] for node in package()["nodes"] if node["kind"] == "subpattern"}
    expected = {case["id"]: case for case in cases}
    assert len(cases) == len(expected) == 40
    for case in cases:
        assert case["statement"] and case["subpattern_id"] in vocabulary
        assert "looks_like" not in case or case["looks_like"] in vocabulary
    if args.prompts:
        public = [{key: case[key] for key in ("id", "statement")} for case in cases]
        args.prompts.write_text(json.dumps(public, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
    if not args.predictions:
        print("40 classification fixtures validated.")
        return
    supplied = json.loads(args.predictions.read_text(encoding="utf-8"))
    predictions = {row["id"]: row for row in supplied}
    if len(predictions) != len(supplied) or set(predictions) != set(expected):
        parser.error("Include exactly one prediction for each fixture ID.")
    correct, correct_traps, traps, wrong_vocabulary = 0, 0, 0, 0
    for id, case in expected.items():
        proposal = predictions[id]["subpattern_id"]
        correct += proposal == case["subpattern_id"]
        wrong_vocabulary += proposal is not None and proposal not in vocabulary
        if "looks_like" in case:
            traps += 1
            correct_traps += proposal == case["subpattern_id"]
    costs = [row["cost_usd"] for row in supplied if isinstance(row.get("cost_usd"), (int, float))]
    latency = [row["latency_ms"] for row in supplied if isinstance(row.get("latency_ms"), (int, float))]
    print(json.dumps({
        "top1": {"correct": correct, "total": len(cases)},
        "traps": {"correct": correct_traps, "total": traps},
        "out_of_vocabulary": wrong_vocabulary,
        "abstained": sum(row["subpattern_id"] is None for row in supplied),
        "median_latency_ms": statistics.median(latency) if latency else None,
        "total_reported_cost_usd": float(sum(costs)) if costs else None,
        "cost_samples": len(costs),
    }, indent=2))


if __name__ == "__main__":
    main()
