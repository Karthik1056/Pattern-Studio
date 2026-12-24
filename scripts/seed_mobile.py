"""Validate the checked-in taxonomy and bundle it into the Android app."""

import argparse
import json
from pathlib import Path

from seed_sheets import read_sheet_seeds, reviewed_patterns

ROOT = Path(__file__).resolve().parents[1]
DATA = ROOT / "data" / "taxonomy"
ASSET = ROOT / "apps" / "mobile" / "assets" / "taxonomy.json"


def package():
    domains = "fnd arr src dp ds gra mat str qry trk".split()
    nodes = [node for domain in domains for node in json.loads(
        (DATA / f"{domain}.json").read_text(encoding="utf-8")
    )]
    by_id = {node["id"]: node for node in nodes}
    assert len(by_id) == len(nodes), "Duplicate taxonomy ID"
    assert len({node["slug"] for node in nodes}) == len(nodes), "Duplicate slug"
    assert {node["id"].lower() for node in nodes if node["kind"] == "domain"} == set(domains)
    originals = json.loads((DATA / "original_problems.json").read_text(encoding="utf-8"))
    add_reviewed_examples(by_id, originals)
    done = set()

    def check_prerequisites(key, chain):
        if key in chain:
            raise ValueError(f"Prerequisite cycle: {key}")
        if key in done:
            return
        for prerequisite in by_id[key]["prerequisites"]:
            check_prerequisites(prerequisite, chain | {key})
        done.add(key)

    sparse = 0
    daily_eligible = []
    for node in nodes:
        key = node["id"]
        assert node["name"].strip() and node["definition"].strip(), key
        assert node["signals"] and node["track"] in ("core", "optional"), key
        if node["kind"] == "domain":
            assert node["parent_id"] is None, key
        else:
            expected = "domain" if node["kind"] == "pattern" else "pattern"
            assert by_id[node["parent_id"]]["kind"] == expected, key
            assert 1 <= node["tier"] <= 5, key
        check_prerequisites(key, set())
        if node["kind"] == "subpattern":
            identities = {(item["source"], item["source_id"]) for item in node["canonical"]}
            assert len(identities) == len(node["canonical"]), key
            for item in node["canonical"]:
                if item["source"] == "leetcode":
                    assert item.keys() <= {"source", "source_id", "title", "url", "verified"}, item
                    assert item["source_id"].isdigit(), item
                    if item["verified"]:
                        assert item["title"] and item["url"].startswith("https://leetcode.com/problems/"), item
            verified = sum(item["verified"] for item in node["canonical"])
            if verified < 3:
                sparse += 1
                assert node["canonical_gap"].strip(), key
            if (verified >= 3 and node["active"] and node["track"] == "core" and
                node["tier"] <= 3 and any(trap.strip() for trap in node["traps"])):
                daily_eligible.append(key)
    recognition = json.loads((DATA / "recognition.json").read_text(encoding="utf-8"))
    for entry in recognition["signals"] + recognition["mappings"] + recognition["confusable_pairs"]:
        assert all(key in by_id for key in entry["nodes"]), entry
    for item in recognition["unmapped"]:
        assert item["source"] and item["label"] and item["owner"] and item["status"] in {
            "open", "mapped", "new_node", "ignored",
        }, item
    reference = json.loads((DATA / "leetcode_reference_tags.json").read_text(encoding="utf-8"))
    tags = reference["tags"]
    mapped_tags = {entry["label"] for entry in recognition["mappings"] if entry["source"] == "leetcode"}
    assert len(tags) == len(set(tags)), "Duplicate LeetCode reference tag"
    assert mapped_tags == set(tags), f"LeetCode static coverage gap: {sorted(mapped_tags ^ set(tags))}"
    print(f"LeetCode static tags: {len(tags)}/{len(tags)} mapped")
    print(f"Pattern of the Day readiness: {len(daily_eligible)} eligible")
    prompts = json.loads((DATA / "prompts.json").read_text(encoding="utf-8"))
    assert set(prompts) == {f"T{i}" for i in range(1, 9)}
    assert len({entry["id"] for entry in originals}) == len(originals)
    for entry in originals:
        assert by_id[entry["target_subpattern_id"]]["kind"] == "subpattern", entry
        assert entry["title"] and entry["statement"] and entry["source"] == "original", entry
    print(f"{len(nodes)} nodes, {sparse} documented example gaps, "
          f"{sum(n['kind'] == 'subpattern' and not n['traps'] for n in nodes)} sub-patterns missing traps, "
          f"{len(recognition['unmapped'])} tracked mapping gaps")
    return {"version": 1, "nodes": nodes, "recognition": recognition, "prompts": prompts,
            "originals": originals, "leetcode_reference_tags": tags}


def add_reviewed_examples(by_id, originals):
    source_rows = {
        (row["source"], row["source_id"]): row
        for sheet in read_sheet_seeds() for row in sheet["items"]
    }
    traps = json.loads((DATA / "reviewed_traps.json").read_text(encoding="utf-8"))
    for node_id, trap in traps.items():
        node = by_id[node_id]
        assert node["kind"] == "subpattern" and trap.strip(), node_id
        if trap not in node["traps"]:
            node["traps"].append(trap)
    def add(source, label):
        node = by_id[label]
        assert node['kind'] == 'subpattern', label
        canonical = node['canonical']
        example = {key: source.get(key) for key in ('source', 'source_id', 'title', 'url')}
        example['verified'] = True
        for previous in canonical:
            if (previous['source'], previous['source_id']) == (source['source'], source['source_id']):
                previous.update(example)
                break
        else:
            if sum(item['verified'] for item in canonical) < 3:
                canonical.append(example)

    for identity, labels in reviewed_patterns().items():
        assert isinstance(labels, list) and labels and len(set(labels)) == len(labels), identity
        for label in labels:
            add(source_rows[identity], label)
    for original in originals:
        add(original, original['target_subpattern_id'])
    for node in by_id.values():
        if node['kind'] == 'subpattern' and sum(item['verified'] for item in node['canonical']) >= 3:
            node.pop('canonical_gap', None)


if __name__ == "__main__":
    arg_parser = argparse.ArgumentParser()
    arg_parser.add_argument("--check", action="store_true")
    args = arg_parser.parse_args()
    encoded = json.dumps(package(), ensure_ascii=False, separators=(",", ":")) + "\n"
    if args.check:
        assert ASSET.read_text(encoding="utf-8") == encoded, "Run python scripts/seed_mobile.py"
    else:
        ASSET.parent.mkdir(parents=True, exist_ok=True)
        ASSET.write_text(encoded, encoding="utf-8")
