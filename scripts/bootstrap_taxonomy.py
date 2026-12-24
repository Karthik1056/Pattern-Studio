"""Transcribe PLAN.md §9–11 into editable seed files. Run only for an initial seed."""

import json
import re
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
PLAN = (ROOT / "PLAN.md").read_text(encoding="utf-8-sig")
CATALOGUE = PLAN.split("## 9. Taxonomy catalogue", 1)[1].split("## 10.", 1)[0]
NODE_ID = r"[A-Z]+\.[A-Z0-9]+"
SUB_ID = NODE_ID + r"\.(?:\d+|T)"

VERIFIED = {
    76: ("Minimum Window Substring", "minimum-window-substring"),
    209: ("Minimum Size Subarray Sum", "minimum-size-subarray-sum"),
    560: ("Subarray Sum Equals K", "subarray-sum-equals-k"),
    862: ("Shortest Subarray with Sum at Least K", "shortest-subarray-with-sum-at-least-k"),
    918: ("Maximum Sum Circular Subarray", "maximum-sum-circular-subarray"),
    1423: ("Maximum Points You Can Obtain from Cards", "maximum-points-you-can-obtain-from-cards"),
    1658: ("Minimum Operations to Reduce X to Zero", "minimum-operations-to-reduce-x-to-zero"),
    2134: ("Minimum Swaps to Group All 1's Together II", "minimum-swaps-to-group-all-1s-together-ii"),
}
ORIGINAL = {
    "ARR.SW.8": [("ring-road-lamps", "Ring Road Lamps")],
    "ARR.SW.9": [("spike-control", "Spike Control")],
    "ARR.SW.10": [("duplicate-pairs", "Duplicate Pairs")],
    "SRC.GR.2": [("hill-emergency-posts", "Hill Emergency Posts")],
}
VERIFIED_CSES = {
    "ARR.SW.6": [("3221", "Sliding Window Minimum")],
    "ARR.MS.6": [("3221", "Sliding Window Minimum")],
    "ARR.SW.7": [("1077", "Sliding Window Cost")],
    "DS.HP.3": [("1077", "Sliding Window Cost")],
    "ARR.PS.1": [("1646", "Static Range Sum Queries")],
    "ARR.KD.1": [("1643", "Maximum Subarray Sum")],
    "DP.KN.1": [("1158", "Book Shop")],
    "GRA.TS.1": [("1679", "Course Schedule")],
}
CONFUSABLE = [
    ("ARR.SW", "ARR.PS.2"), ("ARR.SW", "ARR.TP.1"), ("SRC.GR", "DP"),
    ("DP", "SRC.BT"), ("GRA.BF", "GRA.SP.1"), ("GRA.SP.1", "GRA.SP.3"),
    ("GRA.DF", "GRA.BF"), ("DS.UF", "GRA.DF"), ("SRC.BS.1", "SRC.BS.6"),
    ("DS.HP", "ARR.SO"), ("ARR.ST", "ARR.MS"), ("QRY.SG", "QRY.BT", "QRY.RQ.2"),
    ("DS.TRIE", "ARR.AH.2"), ("ARR.KD", "ARR.PS.9"), ("SRC.GR.1", "SRC.IV.1"),
    ("DP.CN", "MAT.CB"), ("GRA.TS", "GRA.DF.2"), ("DS.HP.3", "DS.OR.3"),
]
SLIDING_BRUTE_FORCE = {
    1: "Recompute the aggregate for each length-K interval.",
    2: "Enumerate every interval and keep the longest valid one.",
    4: "Test each possible interval independently and count matches.",
    5: "Compare the full frequency requirement against each interval.",
    6: "Scan each window again to find its maximum or minimum.",
    7: "Sort each window, then read its median or search for its nearest value.",
    8: "For each starting index, visit every item in the wrapped window.",
}


def plain(value):
    return re.sub(r"[`*]", "", value).strip(" ;.")


def references(text, node_id):
    ids = set()
    for group in re.findall(r"\bLC ((?:\d+(?:\s*\([^)]*\))?\s*(?:,\s*(?=\d)|[-–](?=\d)|(?!\d)))+)", text):
        for token in re.split(r",\s*", re.sub(r"\([^)]*\)", "", group)):
            values = [int(v) for v in re.findall(r"\d+", token)]
            if len(values) == 2:
                ids.update(range(values[0], values[1] + 1))
            else:
                ids.update(values)
    if node_id == "ARR.SW.3":
        ids.discard(1658)
    if node_id == "ARR.SW.2":
        ids.add(1658)
    results = []
    for num in sorted(ids):
        title, slug = VERIFIED.get(num, (None, None))
        results.append({"source": "leetcode", "source_id": str(num), "title": title,
                        "url": f"https://leetcode.com/problems/{slug}/" if slug else None,
                        "verified": slug is not None})
    results.extend({"source": "original", "source_id": slug, "title": title,
                    "url": None, "verified": True}
                   for slug, title in ORIGINAL.get(node_id, []))
    results.extend({"source": "cses", "source_id": num, "title": title,
                    "url": f"https://cses.fi/problemset/task/{num}/", "verified": True}
                   for num, title in VERIFIED_CSES.get(node_id, []))
    return results


def row(line):
    return [part.strip() for part in re.split(r"(?<!\\)\|", line.strip())[1:-1]]


def catalogue():
    nodes = {}

    def add(key, title, parent, kind, detail="", trap="", citations="", idea=""):
        title = plain(title)
        node = {
            "id": key, "slug": key.lower().replace(".", "-"), "name": title,
            "parent_id": parent, "kind": kind, "track": "optional" if key.startswith("TRK") else "core",
            "active": True, "definition": plain(detail) if detail else title,
            "signals": [title], "aliases": [], "prerequisites": [],
        }
        if kind != "domain":
            node.update(tier=2, knowledge_kind="technique")
        if kind == "subpattern":
            examples = references(citations, key)
            node.update(brute_force=None, optimization=plain(idea) or None,
                        traps=[plain(trap)] if plain(trap).strip("|") else [],
                        canonical=examples)
            if sum(example["verified"] for example in examples) < 3:
                node["canonical_gap"] = "Fewer than three verified examples in the approved research sample."
        nodes[key] = node
        return node

    domain, parent, header = None, None, []
    current_tier = 2
    for line in CATALOGUE.splitlines():
        if match := re.match(r"### D\d\. ([A-Z]+): (.+)", line):
            domain, parent = match[1], None
            add(domain, match[2], None, "domain")
        elif match := re.match(r"#### (" + NODE_ID + "): (.+)", line):
            parent = match[1]
            add(parent, match[2], domain, "pattern")
        elif domain and line.startswith("|"):
            cells = row(line)
            if len(cells) < 2:
                continue
            if cells[0] == "ID":
                header = cells
            elif re.fullmatch(SUB_ID, plain(cells[0])) and parent:
                values = dict(zip(header, cells))
                idea = values.get("Idea", "")
                add(plain(cells[0]), cells[1], parent, "subpattern", idea,
                    values.get("Trap", ""), values.get("Canonical", values.get("Canonical / source", "")),
                    idea)["tier"] = current_tier
            elif re.fullmatch(NODE_ID, plain(cells[0])):
                parent = plain(cells[0])
                current_tier = {"FND": 1, "DP": 3, "QRY": 4}.get(domain, 2)
                parent_node = add(parent, cells[1], domain, "pattern")
                parent_node["tier"] = current_tier
                details = cells[2] if len(cells) > 2 else ""
                trap = cells[4] if header and header[-1] == "Trap" and len(cells) > 4 else ""
                grouped = list(re.finditer(r"`\.(\d+)`\s*", details))
                if grouped:
                    for i, match in enumerate(grouped):
                        body = details[match.end():grouped[i+1].start() if i+1 < len(grouped) else len(details)]
                        name = re.split(r"\s+\(LC |;\s*CSES ", body)[0]
                        key = f"{parent}.{match[1]}"
                        add(key, name, parent, "subpattern", trap=trap, citations=body)["tier"] = current_tier
                elif details:
                    if domain in ("FND", "TRK") or parent in ("DP.SO", "DP.TD", "MAT.IN", "MAT.CN", "QRY.HD", "QRY.RM", "QRY.TA"):
                        delimiter = ";" if ";" in details else ","
                        for i, piece in enumerate(details.split(delimiter), 1):
                            if plain(piece):
                                add(f"{parent}.{i}", piece, parent, "subpattern", trap=trap)["tier"] = current_tier
                    else:
                        add(f"{parent}.1", details if not details.startswith("see ") else cells[1],
                            parent, "subpattern", detail=details, citations=details)["tier"] = current_tier
        elif parent:
            if tier := re.search(r"\*\*Tier:\*\* (\d)", line):
                current_tier = int(tier[1])
                nodes[parent]["tier"] = current_tier
            if kind := re.search(r"\*\*Kind:\*\* ([a-z_]+)", line):
                nodes[parent]["knowledge_kind"] = kind[1]
            if signals := re.search(r"\*\*Signals:\*\* (.+)", line):
                nodes[parent]["signals"] += [plain(s).strip('"') for s in signals[1].split(",") if plain(s)]
            anchors = list(re.finditer(r"`(" + re.escape(parent) + r"\.(?:\d+|T))`\s*", line))
            for i, anchor in enumerate(anchors):
                body = line[anchor.end():anchors[i+1].start() if i+1 < len(anchors) else len(line)]
                body = re.split(r"\. (?:Traps?|Tags|CF tag|BFS queues):? ", body)[0]
                name = re.split(r"\s+\((?:LC |see |CF |O\(|cp-algorithms)|;\s*(?:CSES|CF|cp-algorithms)", body)[0]
                add(anchor[1], name, parent, "subpattern", citations=body)["tier"] = current_tier
    for entry in list(nodes.values()):
        if entry["kind"] == "pattern" and not any(n["parent_id"] == entry["id"] for n in nodes.values()):
            add(entry["id"] + ".1", entry["name"], entry["id"], "subpattern")
    return nodes


def rows_between(start, end):
    body = PLAN.split(start, 1)[1].split(end, 1)[0]
    return [row(line) for line in body.splitlines() if line.startswith("| ")][1:]


def target_ids(text, nodes):
    return list(dict.fromkeys(
        token.rstrip(".*") for token in re.findall(r"`([A-Z][A-Z0-9.*]+)`", text)
        if token.rstrip(".*") in nodes
    ))


def write_seeds():
    nodes = catalogue()
    overrides = {
        "ARR.SW.3": ("Find the smallest window that satisfies all requirements.",
                     "Check every contiguous interval and keep the smallest valid one.",
                     "Expand until valid, then shrink while validity holds.",
                     ["Negative values can break monotonicity."], ["minimum window", "shortest window"],
                     ["ARR.TP.2", "ARR.AH.1"]),
        "ARR.SW.9": ("Maintain a contiguous window subject to multiple conditions.",
                     "Check every range against all limits.",
                     "Update each tracked condition on insertion and shrink until all conditions hold.",
                     ["Use the correct inclusive boundary for each condition."], ["Spike Control"], ["ARR.SW.2"]),
        "ARR.SW.10": ("Maintain a derived frequency aggregate in a fixed-size window.",
                      "Recount all frequencies independently in every window.",
                      "Adjust the aggregate before and after changing each frequency.",
                      ["A frequency may leave the counted value on insertion or removal."],
                      ["Duplicate Pairs"], ["ARR.SW.1"]),
    }
    for key, values in overrides.items():
        fields = ("definition", "brute_force", "optimization", "traps", "aliases", "prerequisites")
        nodes[key].update(zip(fields, values))
    for ordinal, brute_force in SLIDING_BRUTE_FORCE.items():
        nodes[f"ARR.SW.{ordinal}"]["brute_force"] = brute_force
    nodes["ARR.SW.T"]["brute_force"] = "Enumerate windows and test the condition, including negative values."
    nodes["ARR.SW.T"]["optimization"] = "Choose a prefix-state method when growing the window can change validity in either direction."
    signals = []
    for signal, candidates in rows_between("### 10.3 ", "### 10.4 "):
        targets = target_ids(candidates, nodes)
        if targets:
            signals.append({"text": plain(signal), "nodes": targets})
    mappings = []
    sources = ["leetcode", "codeforces", "cses", "cp_algorithms", "neetcode", "striver", "interview"]
    for number, source in enumerate(sources, 2):
        for cells in rows_between(f"### 11.{number} ", f"### 11.{number+1} "):
            targets = target_ids(cells[-1], nodes)
            if targets:
                mappings.append({"source": source, "label": plain(cells[0]), "nodes": targets})
    pairs = [{"pair": plain(name), "discriminator": plain(text), "nodes": list(targets)}
             for (name, text), targets in zip(rows_between("### 10.4 ", "### 10.5 "), CONFUSABLE, strict=True)]
    base = ROOT / "data" / "taxonomy"
    base.mkdir(parents=True, exist_ok=True)
    for domain, entry in nodes.items():
        if entry["kind"] == "domain":
            entries = [n for k, n in nodes.items() if k == domain or k.startswith(domain + ".")]
            (base / f"{domain.lower()}.json").write_text(json.dumps(entries, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
    (base / "recognition.json").write_text(json.dumps({
        "signals": signals, "mappings": mappings, "confusable_pairs": pairs,
        "unmapped": [
            {"source": "cses", "label": label, "owner": "Catalogue maintainer", "status": "open"}
            for label in ["Interactive Problems", "Bitwise Operations", "Construction Problems",
                          "Advanced Graph Problems", "Counting Problems", "Additional Problems I", "Additional Problems II"]
        ],
    }, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
    print(f"Seeded {len(nodes)} nodes")


if __name__ == "__main__":
    if (ROOT / "data" / "taxonomy" / "arr.json").exists():
        raise SystemExit("The taxonomy already exists. Edit its seed files and run scripts/seed_mobile.py.")
    write_seeds()
