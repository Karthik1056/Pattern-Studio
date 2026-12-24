# Incremental Copy Prompt (+5 Cycle) Design

## Intent
Let learners grow a sub-pattern's problem bank in cycles (10 → +5 → +5 → +5…) by automatically passing all existing generated problems for that sub-pattern when copying a follow-up prompt.

## Goals
- Keep the first prompt copy (0 saved generated problems for the sub-pattern) identical to today: requests 10 problems using `T1`.
- When 1 or more generated problems already exist for the sub-pattern across any of its batches, emit a +5 follow-up prompt containing:
  - the existing `Required target context` JSON brief,
  - a numbered list of every existing problem (title + short 1-line summary — Option 1),
  - instructions to create 5 new, non-duplicate problems with the same `=====` and return-log format (`SLOT: (1–5)`).
- Keep pasted +5 batches as separate practice sets (`batches` records) with zero breaking changes to storage schema or daily selection.
- Render only populated slots for existing practice sets in the Practice ladder (no empty filler rows for 5-problem batches) and show problem counts in the set selector.
- Warn (non-blocking) on paste preview when a pasted title matches an existing generated problem in the same sub-pattern.
- Allow toggling between initial 10 and follow-up +5 in Prompt Studio.

## Non-Goals
- Changing the hosted backend `POST /api/pattern-studio/generate` endpoint (remains fixed at 10 problems).
- Changing `data/taxonomy/prompts.json` or `scripts/seed_mobile.py` (stays at `T1`–`T8` with no seed schema bump).
- Blocking duplicate pastes automatically (warn only so the user keeps control).

## Approaches Considered
1. **Dynamic follow-up builder in `Store` (chosen)** — `Store.generatedProblems(nodeId)` collects all saved generated problems chronologically; `Store.generationPrompt` switches to a +5 follow-up format with `Title — short summary` context when existing problems are present. Avoids schema/seed migrations and keeps `T1`–`T8` intact.
2. **Add a `T9` template in `prompts.json`** — Requires updating `scripts/seed_mobile.py`, regenerating `assets/taxonomy.json`, and keeps prompt-edit backup validation coupled. Unnecessary complexity for a single small change.
3. **Pass full problem statements** — Strongest context, but bloats clipboard prompts quickly after 20–30 problems.

## Decisions
- Context format: **Option 1 — Title + short summary** (strip trailing `Constraints`/`Example`/`Input`/`Output` sections, collapse whitespace, keep first sentence up to 160 chars).
- Ordering: chronological by batch `created_at` ascending, then `slot_index` ascending, so problem numbers remain stable across cycles.
- Button label: `Copy prompt` when 0 saved problems exist; `Copy prompt (+5)` when 1+ exist.
- Batch display: `Practice set N (K problems)` in the dropdown; show only actual slots when a batch has problems, and 1–10 empty placeholders only when no batch exists yet.
- Import button label: `Import K problem(s)` instead of `Import K of 10 slots`.
