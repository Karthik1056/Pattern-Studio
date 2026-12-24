"""Run the Phase 0 fixture and source-list checks with Python's standard library."""

import json
import re
from pathlib import Path


HERE = Path(__file__).resolve().parent
PLAN = HERE.parents[1] / "PLAN.md"
FIXTURES = HERE.parents[1] / "tests" / "fixtures" / "paste"
SECTION = re.compile(r"^(DESCRIPTION|CODE|NOTES):\s*$", re.IGNORECASE)
HEADER = re.compile(r"^([A-Za-z][A-Za-z_ ]*):\s*(.*)$")
DELIMITER = re.compile(r"^\s*(?:=====|### Problem \d+)\s*$", re.IGNORECASE)
FENCE = re.compile(r"^\s*```([\w+#-]*)\s*$")
TITLED_FIELDS = {
    "TITLE", "SOURCE", "PATTERN", "SUBPATTERN", "DIFFICULTY", "LANGUAGE",
    "RECOGNITION", "TIME", "HINTS", "CONFIDENCE",
}
SAMPLE_ALIASES = {
    "multiconstraintwindow": "ARR.SW.9",
    "frequencytrackingfixedwindow": "ARR.SW.10",
    "arrsw9": "ARR.SW.9",
    "arrsw10": "ARR.SW.10",
}


def duration_seconds(value):
    value = value.strip().lower()
    if value.isdecimal():
        return int(value) * 60
    parts = re.fullmatch(r"(?:(\d+)h)?(?:(\d+)m)?(?:(\d+)s)?", value)
    if parts and value:
        hours, minutes, seconds = (int(n or 0) for n in parts.groups())
        return hours * 3600 + minutes * 60 + seconds
    return None


def parse(raw):
    lines = raw.splitlines()
    fields, extra = {}, {}
    sections = {name: [] for name in ("DESCRIPTION", "CODE", "NOTES")}
    first = next((line for line in lines if line.strip()), "")
    labelled = bool(HEADER.match(first))
    if labelled:
        current = None
        fenced = False
        for line in lines:
            section = SECTION.match(line)
            if section and not fenced:
                current = section[1].upper()
            elif current:
                sections[current].append(line)
                if FENCE.match(line):
                    fenced = not fenced
            elif match := HEADER.match(line):
                key, value = match[1].upper().strip(), match[2].strip()
                (fields if key in TITLED_FIELDS else extra)[key] = value
    elif first:
        title_index = lines.index(first)
        fields["TITLE"] = first.strip()
        body = lines[title_index + 1:]
        first_fence = next((i for i, line in enumerate(body) if FENCE.match(line)), len(body))
        sections["DESCRIPTION"] = body[:first_fence]
        if first_fence < len(body):
            end = next((i for i in range(first_fence + 1, len(body)) if FENCE.match(body[i])), None)
            sections["CODE"] = body[first_fence:] if end is None else body[first_fence:end + 1]
            if end is not None:
                sections["NOTES"] = body[end + 1:]

    code = sections["CODE"]
    fence_tag = ""
    warnings = []
    while code and not code[0].strip():
        code = code[1:]
    while code and not code[-1].strip():
        code = code[:-1]
    if code and (opening := FENCE.match(code[0])):
        fence_tag = opening[1]
        if len(code) > 1 and FENCE.match(code[-1]):
            code = code[1:-1]
        else:
            code = code[1:]
            warnings.append("unclosed code fence")
    code = "\n".join(code)
    supplied_label = fields.get("SUBPATTERN")
    normalized = re.sub(r"[^a-z0-9]", "", (supplied_label or "").lower())
    language = fence_tag or fields.get("LANGUAGE")
    if not language and re.search(r"^\s*#include\b", code, re.MULTILINE):
        language = "cpp"
    return {
        "raw": raw,
        "title": fields.get("TITLE"),
        "language": {"c++": "cpp", "py": "python"}.get((language or "").lower(), language),
        "code": code or None,
        "statement": "\n".join(sections["DESCRIPTION"]).strip(),
        "notes": "\n".join(sections["NOTES"]).strip(),
        "recognition_seconds": duration_seconds(fields.get("RECOGNITION", "")),
        "total_seconds": duration_seconds(fields.get("TIME", "")),
        "subpattern_id": SAMPLE_ALIASES.get(normalized),
        "unmatched": supplied_label if normalized and normalized not in SAMPLE_ALIASES else None,
        "extra": extra,
        "warnings": warnings,
    }


def split_bulk(raw):
    blocks, current = [], []
    fenced = False
    for line in raw.splitlines(keepends=True):
        if not fenced and DELIMITER.match(line):
            if "".join(current).strip():
                blocks.append("".join(current))
            current = []
        else:
            current.append(line)
            if FENCE.match(line):
                fenced = not fenced
    if "".join(current).strip():
        blocks.append("".join(current))
    return blocks


def check_fixtures():
    expected = {
        "labelled": {"title": "Spike Control", "subpattern_id": "ARR.SW.9",
                     "language": "cpp", "recognition_seconds": 240,
                     "total_seconds": 2100, "extra": {"TRACE": "sum, spikes"}},
        "statement": {"title": "Duplicate Pairs", "subpattern_id": "ARR.SW.10", "code": None},
        "free": {"title": "Hill Emergency Posts", "language": "cpp",
                 "notes": "Clip the right endpoint before bucketing.", "subpattern_id": None},
        "malformed": {"subpattern_id": None, "unmatched": "Imaginary Window",
                      "language": "cpp", "warnings": ["unclosed code fence"]},
    }
    count = 0
    for name, fields in expected.items():
        raw = (FIXTURES / f"{name}.txt").read_bytes().decode("utf-8")
        draft = parse(raw)
        for key, value in {**fields, "raw": raw}.items():
            assert draft[key] == value, (name, key, draft[key], value)
            count += 1
        assert draft["statement"], name
        count += 1
        if name in ("labelled", "free", "malformed"):
            assert "#include" in draft["code"], name
            count += 1
    raw = (FIXTURES / "bulk.txt").read_bytes().decode("utf-8")
    drafts = [parse(block) for block in split_bulk(raw)]
    assert [draft["title"] for draft in drafts] == [
        "Ring Road Lamps", "Duplicate Pairs", "Spike Control",
    ]
    assert all(draft["statement"] and draft["code"] is None for draft in drafts)
    assert [duration_seconds(s) for s in ("45s", "4m", "1h20m", "35", "invalid")] == [
        45, 240, 4800, 2100, None,
    ]
    print(f"Parser prototype: 5/5 fixture scenarios, {count + 3} assertions passed")


def table_labels(text, start, end):
    section = text.split(start, 1)[1].split(end, 1)[0]
    lines = [line for line in section.splitlines() if line.startswith("| ")]
    return {line.split("|")[1].strip(" `") for line in lines[1:]}


def check_source_lists():
    plan = PLAN.read_text(encoding="utf-8-sig")
    snapshot = json.loads((HERE / "source_lists.json").read_text(encoding="utf-8"))
    for source, separators in {
        "CSES": ("### 11.4 ", "### 11.5 "),
        "Codeforces visible rows": ("### 11.3 ", "### 11.4 "),
    }.items():
        observed = set(snapshot[source])
        planned = table_labels(plan, *separators)
        print(f"{source}: {len(observed)} seen, {len(observed & planned)} exact labels in plan")
        print("  New:", ", ".join(sorted(observed - planned)) or "none")
        print("  Plan labels absent from sample:", ", ".join(sorted(planned - observed)) or "none")
    print(f"CSES: {sum(snapshot['CSES'].values())} task links")
    print("Codeforces and LeetCode live tag unions: unavailable; run scripts/seed_mobile.py for static LeetCode coverage")


def inventory_plan():
    plan = PLAN.read_text(encoding="utf-8-sig")
    catalogue = plan.split("## 9. Taxonomy catalogue", 1)[1].split("## 10.", 1)[0]
    anchors = set(re.findall(r"`([A-Z]+\.[A-Z0-9]+\.(?:\d+|T))`", catalogue))
    leetcode_ids = set(re.findall(r"\bLC (\d+)", catalogue))
    print(f"Plan inventory: {len(anchors)} distinct fully qualified sub-pattern IDs mentioned")
    print(f"  {len(leetcode_ids)} unique first IDs in matching LC citation runs (lower bound)")


if __name__ == "__main__":
    check_fixtures()
    check_source_lists()
    inventory_plan()
