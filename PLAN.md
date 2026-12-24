# DSA Pattern Mastery Platform: Full Specification

## Current V1 decisions

- Android-only and single-user. Flutter/Dart owns practice, with local SQLite accessed through a repository and versioned schema upgrades. Prisma, Postgres and practice-data cloud sync are outside V1. Drift and Riverpod remain possible future changes.
- The optional TypeScript generation proxy keeps the Gemini key server-side and stores only generation receipts and daily budget reservations in its own SQLite database. The learner enters a proxy access token in Android, where Android Keystore protects it. The app also supports Copy prompt and local import. Never bundle any credentials.
- LeetCode is reference-only. Use number, title, and link from reviewed references or curated lists. Difficulty may be entered by the learner in the logger. Audit the committed section 11.2 tag list. Codeforces and AtCoder Problems remain candidates for optional authorized metadata adapters.
- The Phase 2 Pattern of the Day selector may choose only active core Tier 1 to 3 sub-patterns with at least one trap and three distinct verified examples. Prioritize those tiers when editing the catalogue. Higher tiers remain browsable as reference.
- Android acceptance requires three saved attempts, airplane mode, force-close and reopen, and an identity/content comparison. Measure ten paste-to-save attempts on the target device and report the median, which must be under 30 seconds.

**Version:** 1.0 | **Date:** 2026-12-16 | **Owner:** Karthik | **Audience:** Codex (research and implementation agent)

> Kickoff prompt to give Codex (short on purpose):
> Read this entire document before writing code. Verify every external source and API it lists against the live sites, build the pattern catalogue as data and not as hard-coded logic, and send me a written plan and a list of anything you could not verify before you implement. Ask me only about the decisions listed in the open questions section.

---

## Table of contents

1. Vision and goals
2. Design principles
3. Scope, users, non-goals
4. Glossary
5. Feature specification (F1 to F13)
6. The Daily Card (deep dive)
7. Surprise Me (deep dive)
8. Taxonomy: structure and rules
9. Taxonomy catalogue (domains D0 to D9)
10. Recognition layer (signals, constraints, confusable pairs)
11. Coverage contract and mapping tables
12. External sources and APIs
13. Ingestion pipeline
14. Data model (SQL)
15. Paste-and-parse and LLM extraction spec
16. Selection and scheduling algorithms
17. Analytics definitions
18. Prompt templates
19. Architecture, tech stack, API endpoints
20. UI/UX screens
21. Phases and acceptance tests
22. Research tasks for Codex (checklist)
23. Risks and open questions

---

## 0. Rules for Codex (read before anything else)

1. **Taxonomy is data.** The catalogue in sections 9 to 11 must be shipped as seed files (`/data/taxonomy/*.yaml` or `.json`), loaded into the database by a seeding script, and editable from an admin screen. Do not hard-code pattern names in application logic.
2. **Verify, do not assume.** Anything marked `VERIFY` was gathered from public pages during a research session on 2026-12-16 or written from memory. Confirm it live before depending on it. Record the result in `RESEARCH_NOTES.md` (what you checked, URL, date, result, anything that changed).
3. **Never invent problem metadata.** Titles, numbers, difficulty, tags and links for third-party problems must come from a fetched source or from the user. If a field is unknown, leave it null.
4. **Respect copyright and terms of service.** For third-party problems store metadata only (source, id, title, slug, URL, difficulty, rating, tags). Store a problem statement only if the user pasted it. Use official APIs where they exist. For unofficial endpoints, cache aggressively, rate-limit, identify the client honestly, and make every external fetch optional so the app works offline with seed data.
5. **No silent data loss.** Every import is a job with a log. Every user-visible number (streaks, strength scores) must be recomputable from raw attempts.
6. **Coverage is a contract.** Section 11 defines what "100% coverage" means and how to audit it. Implement the audit as a script and a CI check.
7. **Ship in phases** (section 21), each with acceptance tests. The first phase must be usable daily.
8. **Export everything** (JSON and Markdown) from day one.

---

## 1. Vision and goals

**Problem.** Solving problems from sheets builds a count, not the skill that wins timed rounds: reading a new story-style problem and recognizing "this is interval stabbing" or "this is a sliding window with a deque". Most trackers log what you solved. This app logs which pattern you recognized, how quickly, what mistake you made, and whether you can do it again a week later.

**Goals**

1. Organize practice by **pattern and sub-pattern**, with a catalogue broad enough to cover every common interview, online-assessment and competitive-programming technique.
2. Let the user **paste a solved problem and code** and have the app detect and file it (pattern, sub-pattern, topic, language, complexity, date), with a confirmation step.
3. Track **sheets** (Striver A2Z, NeetCode 150, Blind 75, LeetCode lists, CSES, custom) and connect each sheet problem to patterns.
4. Give a **daily card** with three tasks: a pattern task, a DSA sheet problem, and a surprise re-solve of something already solved.
5. Run a **weekly revision** (Saturday: 5 questions) and **spaced repetition** on solved problems.
6. Provide **analytics, weekly reports and reminders** that show real strengths and weaknesses.
7. Generate **prompts** the user pastes into an AI assistant to get original practice problems per sub-pattern, and parse the pasted results back.

**Success looks like:** after 8 weeks of daily use, the user can name the pattern of an unseen medium problem within 2 minutes in most cases, and the app can prove or disprove that with data.

---

## 2. Design principles

1. **Recognition first.** The core metric is "did you identify the pattern before coding, and how fast".
2. **Low friction.** Logging must take under 30 seconds. If it takes longer, the user stops.
3. **Data-driven catalogue.** New patterns, sub-patterns and tag mappings are rows, not code.
4. **Confirm before saving.** Auto-detected tags are suggestions. A confirmation step keeps analytics clean.
5. **Honest analytics.** No vanity metrics. Show success rate, time to recognize, relapse rate, and staleness.
6. **Offline-first, export-always.** The app works without network. External fetches enrich it but are never required.
7. **Gentle nudges.** At most one notification per day by default.
8. **Original practice, not copied problems.** Generated problems must be original, not rewrites of known platform problems.

---

## 3. Scope, users, non-goals

**Primary user:** one learner (Karthik) preparing for online assessments and interviews, comfortable with JavaScript and Python, practicing mostly in C++ and Python. Single-user first; schema must not block multi-user later (every table has `user_id`).

**In scope:** everything in section 5.

**Non-goals (version 1)**

- A built-in code judge or code runner (the user solves elsewhere and pastes the result).
- Social features, leaderboards, public sharing.
- System design, DevOps and other-course tracking. The daily log is about patterns and DSA only. The data model keeps a generic `tracks` table so such tracks can be added later without a rewrite, but they are off by default and have no UI in version 1.
- Storing third-party problem statements the user did not paste.

---

## 4. Glossary

| Term | Meaning |
|---|---|
| Domain | Top-level group in the taxonomy (for example Graph, Dynamic Programming) |
| Pattern | A reusable solution shape (for example Sliding Window) |
| Sub-pattern | A specific variant of a pattern (for example Sliding Window, shortest valid window) |
| Problem | A problem statement from any source (sheet, platform, generated, pasted) |
| Attempt | One try at one problem, with code, time, result, notes |
| Sheet | An ordered list of problems from a curriculum (Striver A2Z, NeetCode 150...) |
| Recognition time | Time from first reading a problem to naming its pattern |
| Confidence | The user's 1 to 5 rating of how sure they are they could solve it again |
| Daily Card | The three tasks shown each day (section 6) |
| Surprise | A previously solved problem resurfaced to solve again (section 7) |
| Review | A scheduled re-attempt of a solved problem (spaced repetition) |
| Confusable pair | Two patterns that are commonly mistaken for each other (section 10) |
| Trap problem | A problem that looks like pattern X but is not |

---

## 5. Feature specification

Each feature lists the user story, behavior, edge cases and acceptance criteria (AC).

### F1. Pattern Library

**Story:** "I open Sliding Window and see every sub-pattern with my progress."

**Behavior**
- Three levels: Domain, Pattern, Sub-pattern. Domain page lists patterns with a strength bar. Pattern page lists sub-patterns with status: `not started`, `learning`, `practicing`, `confident`.
- Search across names, aliases and recognition signals (for example typing "contiguous subarray" finds Sliding Window and Prefix Sum).
- Each sub-pattern shows: one-line definition, recognition signals, brute force in one sentence, optimization idea, traps, prerequisites, canonical problems (from the seed catalogue), generated/pasted problems, the user's mistakes log, and the prompt generator button.
- Status changes are automatic (based on attempts and confidence) with a manual override.

**Edge cases:** a problem may belong to several sub-patterns (one primary, any number of secondary). A pattern with zero seed problems must still render.

**AC:** every taxonomy node in section 9 is reachable in at most 3 clicks; search returns results in under 200 ms for the full catalogue; status computation is documented and unit tested.

### F2. Sub-pattern page ("Pattern Studio")

**Story:** "For this sub-pattern I get a prompt, paste back 10 problems, solve them, and log each."

**Behavior**
- **Ladder of 10 slots** per sub-pattern: 2 x L1 (template), 3 x L2 (variation), 2 x L3 (disguised in a story), 1 x L4 (trap: looks like this pattern but is not), 1 x L5 (combined with another pattern), 1 x timed (35 minutes, no hints).
- Each slot is empty, `generated` (statement pasted, not yet solved), `solved`, or `needs revision`.
- Button "Copy prompt for 10 problems" builds the prompt from section 18 using the sub-pattern name, its parent pattern and the ladder.
- Pasting the AI response creates up to 10 problem records, split by a delimiter (section 15), each assigned a slot by order.
- Opening a slot shows the statement, a timer, "I recognized the pattern" button (records recognition time), a hint ladder (signals only, then approach, then full solution request prompt), and a paste box for the final code.

**AC:** pasting a response with 10 delimited problems creates 10 records; a slot can be solved, edited and re-attempted; recognition time is stored per attempt.

### F3. Prompt Studio

**Story:** "I never write prompts by hand."

**Behavior:** a library of prompt templates (section 18) with placeholders filled by the app, a Copy button, and an editor in settings. Templates: generate 10 problems, extra test cases, hint only, review my code, weekly 5-question revision, surprise-style variation, trap problem. Prompts are plain prose and short by default; a "detailed" toggle adds constraints.

**AC:** every template renders with real data from the current screen; placeholders that cannot be filled block the Copy button with a clear message.

### F4. Paste-and-Parse Logger

**Story:** "I paste the problem and my code; the app files it."

**Behavior:** the single most important input screen. One large text area accepts the labelled format (section 15). The parser extracts fields; an optional LLM pass fills gaps. A **confirm screen** shows detected title, source, pattern, sub-pattern (dropdowns restricted to the taxonomy), topic, difficulty, language, time and space complexity, and a list of possible bugs. The user edits and saves. Saving creates or updates a Problem and creates an Attempt.

**Rules**
- Unknown pattern slugs are never created automatically; they go to an "Unmapped" inbox (section 11).
- Duplicate detection: same source id, or same normalized title and >90% statement similarity, offers "add as new attempt on existing problem".
- The raw pasted text is stored unchanged for audit and re-parsing.

**AC:** the five sample pastes in `/tests/fixtures/paste/` parse correctly offline; the confirm screen never saves a pattern outside the taxonomy; re-parsing a stored raw paste reproduces the same fields.

### F5. Sheet and Topic Tracker

**Story:** "I am solving Striver's sheet; logging a problem there should also feed my pattern progress."

**Behavior**
- Import sheets from files (CSV or JSON, schema in section 13) and, where allowed, from APIs. Built-in seeds: Striver A2Z (structure only), NeetCode 150, Blind 75, a CSES list, and a LeetCode-tag browser.
- Each sheet item: step/section, lecture/topic, order, title, links (LeetCode, GFG, others), difficulty, status, date solved, attempts.
- Marking an item solved opens the Logger pre-filled. If the item is already mapped to patterns, the pattern is pre-selected.
- Progress views by sheet, step and topic (for example "Arrays 31/90").
- A single problem can sit in multiple sheets; solving it once updates all.

**AC:** importing the same file twice does not duplicate items; solving a problem in one sheet updates its status in every sheet that contains it.

### F6. Daily Card

See section 6.

### F7. Surprise Me

See section 7.

### F8. Weekly Revision (Saturday 5)

**Story:** "On Saturday I get 5 revision questions drawn from my patterns and my sheet."

**Behavior**
- Generated Saturday morning (configurable weekday). Selects 5 targets using the algorithm in section 16.3: weighted toward weak patterns, stale patterns and lagging sheet topics.
- Two modes per target: **Resurface** (re-solve a previously solved problem) or **Fresh** (copy a prompt that asks an AI for an original problem for that sub-pattern; paste it back; solve; log).
- The revision completes when all 5 are logged. A partial revision carries over once.
- A summary at the end: how many were solved unaided, how many needed hints, which patterns slipped.

**AC:** the five targets are distinct sub-patterns unless fewer than five are eligible; revision history is stored and viewable.

### F9. Spaced repetition (Reviews)

**Story:** "Solved problems come back before I forget them."

**Behavior:** after a solved attempt, schedule reviews by the algorithm in section 16.4 (starting at 3 days). A "Due today" list feeds the Daily Card and Surprise pools. Failing a review shortens the interval; passing lengthens it.

**AC:** the review schedule is deterministic given the attempt history; a unit test table of (history, expected next date) exists.

### F10. Analytics and Weekly Report

Section 17 defines every metric. Screens: activity heatmap, pattern strength radar, per-sheet progress, recognition-time trend, mistake frequency, confusable-pair confusion matrix, staleness list. A weekly report is generated Sunday morning and stored as Markdown and JSON.

**AC:** every chart can be exported as CSV; every metric has a documented formula and a recompute command.

### F11. Reminders

One daily reminder if the Daily Card is incomplete by an evening time (default 20:00), a Saturday revision reminder, and an optional morning "your card is ready" nudge. Max one per day by default. Channels: web push or local notification, plus an optional email digest. Quiet hours supported.

### F12. Import and Export

Export: JSON (full), Markdown (per pattern, with problems and code), CSV (attempts). Import: JSON round trip, CSV for sheets, and a "bulk paste" for historical solved problems. Backups are one click.

### F13. Settings

Daily goal definition (section 6.4), weekday for revision, notification times and quiet hours, default language, prompt template editor, external source toggles and rate limits, LLM provider key (stored locally or server-side, never in client code), theme.

---

## 6. The Daily Card (deep dive)

The daily log is **not** a general to-do list. It is a card with exactly three tasks about patterns and DSA.

### 6.1 The three tasks

| Slot | Name | What it is |
|---|---|---|
| A | Pattern of the Day | One sub-pattern chosen by the app. Task: do a short **recognition drill** and solve **one problem** of that sub-pattern. |
| B | DSA Problem of the Day | One problem from the user's active sheet or topic (for example the next unsolved Striver item). |
| C | Surprise | A locked tile. Tapping it reveals a previously solved problem to solve again (section 7). |

### 6.2 Slot A: Pattern of the Day

1. **Selection:** by section 16.1 (weakness-weighted, avoids repeating the same sub-pattern within 7 days, respects prerequisites).
2. **Recognition drill (3 to 5 minutes, optional but encouraged):** show 3 short problem statements (from the user's own bank, mixed: 1 belongs to today's sub-pattern, 2 are decoys from confusable patterns). The user picks which one belongs. This trains discrimination, not just solving. Result stored as `recognition_drill` events.
3. **Problem:** the next open slot on the sub-pattern ladder (F2). If the ladder has no problem left, the card shows the prompt to generate 10 more.
4. **Completion:** the attempt is logged through the Logger.

### 6.3 Slot B: DSA Problem of the Day

- **Source order:** (1) the active sheet's next unsolved item, (2) if the user set a topic focus, the next unsolved item in that topic, (3) the next unsolved problem from a locally imported sheet.
- **Rule:** never pick a problem already solved unless the sheet has no unsolved items.
- **Skip:** the user may skip once per day; the skipped item returns tomorrow.

### 6.4 Completion and streak rules (configurable)

- Default **daily goal = A + B**. C (Surprise) is a bonus that adds to a separate "surprise streak".
- Alternative presets: "A only", "B only", "A + B + C".
- A day is `complete` when its goal tasks are logged before midnight in the user's timezone. A grace window of 3 hours after midnight can be enabled.
- **Streak freeze:** 1 per week (configurable), applied automatically on a missed day.
- All streak values are derived from `daily_card_items` and attempts, never stored as the only truth.

### 6.5 States

`pending` -> `in_progress` -> `done` | `skipped` | `expired`. Each item records `started_at`, `completed_at`, `attempt_id`, `hint_level_used`.

### 6.6 Acceptance criteria

- A card is generated once per local day, at first open or at the scheduled time, and is stable (reopening shows the same card).
- Regenerating requires an explicit action and is logged.
- The card works offline using already-seeded data.

---

## 7. Surprise Me (deep dive)

**Story:** "I tap the surprise tile and get a problem I solved before, picked so it is useful, and I try it cold."

### 7.1 Pool

All attempts with result `solved` (first attempt or later) belonging to:
- sheet problems the user solved,
- pattern-ladder problems the user solved,
- pasted historical problems,
excluding problems surfaced as a Surprise within the last 14 days (configurable) and problems solved in the last 3 days.

### 7.2 Weighting

For each candidate problem `p`:

```
w(p) = base
     * (1 + staleness_days(p) / 30)
     * (1 + (5 - confidence(p)) / 5)
     * (1 + 0.5 * failed_attempts(p))
     * (1 + weakness(pattern(p)))
     * review_due_boost(p)
```

- `staleness_days`: days since the last attempt.
- `confidence`: latest 1 to 5 rating (default 3).
- `failed_attempts`: attempts that needed the solution or were abandoned.
- `weakness(pattern)`: 0 to 1, from the pattern strength score (section 17).
- `review_due_boost`: 2.0 if a spaced-repetition review is due, else 1.0.
- `base`: 1.0.

Pick by weighted random sampling. Constraint: do not pick the same sub-pattern twice in a row; do not pick the same problem twice within the cooldown.

### 7.3 Modes (chosen by long-press or a dropdown)

| Mode | Pool restriction |
|---|---|
| Any | Whole pool |
| Same pattern | Only sub-patterns equal to today's Pattern of the Day |
| Weak spots | Only problems with confidence <= 2 or failed attempts > 0 |
| Old friends | Only problems not seen in 30+ days |
| Hard mode | Any pool, hints disabled, 35-minute timer |

### 7.4 Reveal rules (this is the point of the feature)

- Show the **statement** the user stored earlier. If none was stored (link-only item), show the title and the link and ask the user to paste the statement when done.
- **Hide** the pattern name, the sub-pattern, previous code and previous notes until the user submits. Seeing the label defeats recognition training.
- A "Reveal pattern hint" button is allowed and counts as hint level 1 (stored).
- Before solving, ask: "Which pattern do you think this is?" (dropdown over the taxonomy). Store the guess and whether it was right.
- After solving, show the previous solution side by side, the old mistakes list, and ask for confidence 1 to 5.

### 7.5 Outcome handling

- Creates a new Attempt linked to the same Problem.
- Updates confidence, schedules the next review (section 16.4), updates pattern strength.
- Records a `surprise_events` row: problem, mode, guess, correct guess, time to guess, time to solve, result, hints.

### 7.6 Empty states

- Pool empty (new user): show "Solve a few problems first" and, optionally, offer a curated starter set from the seed catalogue so the tile is never dead.
- Pool smaller than 5: relax the cooldown and say so.

### 7.7 Acceptance criteria

- Unit tests prove cooldown, mode filters, and that the pattern label is not present in the reveal payload before submission.
- Weighted sampling is reproducible with a seed (for tests) and random in production.
- Surprise results feed the same analytics as normal attempts.

---

## 8. Taxonomy: structure and rules

### 8.1 Honest statement about "all the patterns in the world"

No finite list can be literally complete: competitive programming keeps inventing techniques. So this document does two things instead:

1. It supplies a **broad seed catalogue** (section 9) built from the union of the major public sources (LeetCode topic tags, Codeforces tags, CSES sections, cp-algorithms navigation, NeetCode categories, Striver A2Z steps, and the common interview-pattern lists).
2. It defines a **coverage contract and audit** (section 11) that proves, at any time, that every tag or section from those sources maps to at least one catalogue node, and surfaces anything that does not. New techniques enter through an "Unmapped inbox", not through code changes.

### 8.2 Node kinds and ID scheme

| Level | Kind | Example ID | Example name |
|---|---|---|---|
| 1 | Domain | `ARR` | Arrays, hashing and linear techniques |
| 2 | Pattern | `ARR.SW` | Sliding Window |
| 3 | Sub-pattern | `ARR.SW.3` | Variable window, shortest valid |

Rules:
- IDs are stable and never reused. Renames change `name`, not `id`.
- Every pattern has a `kind_of_knowledge` attribute: `paradigm` (greedy, DP), `technique` (two pointers), `data_structure` (trie), `algorithm` (Dijkstra), `problem_family` (interval scheduling).
- Every sub-pattern must have: one-line definition, recognition signals, brute force in one sentence, optimization idea, at least 3 canonical problems (from at least 2 sources where possible), at least 1 trap, a tier 1 to 5, prerequisite IDs, and external tag mappings.
- A problem has exactly one **primary** sub-pattern and zero or more **secondary** ones.

### 8.3 Seed file schema (YAML)

```yaml
- id: ARR.SW.3
  slug: sliding-window-shortest-valid
  name: Variable window, shortest valid
  parent: ARR.SW
  kind_of_knowledge: technique
  tier: 2
  definition: Expand right until the window is valid, then shrink from the left while it stays valid, recording the shortest length.
  signals:
    - "shortest / minimum length subarray or substring"
    - "at least K", "sum >= target"
    - "contiguous"
  brute_force: Try every start and end, check validity, keep the shortest.
  optimization: Validity is monotone in window growth (positive values), so two pointers visit each index at most twice.
  traps:
    - "Negative numbers break monotonicity: use prefix sums + monotonic deque (LC 862)."
  prerequisites: [ARR.TP.2, ARR.AH.1]
  canonical:
    - {source: leetcode, id: 209, title: Minimum Size Subarray Sum}
    - {source: leetcode, id: 76,  title: Minimum Window Substring}
    - {source: leetcode, id: 1658, title: Minimum Operations to Reduce X to Zero}
  external_tags:
    leetcode: [sliding-window]
    codeforces: [two pointers]
    neetcode: [Sliding Window]
    striver: ["Step 10"]
  aliases: [shortest window, minimum window, smallest subarray]
```

### 8.4 Tiers

| Tier | Meaning |
|---|---|
| 1 | Fundamental (loops, arrays, hashing, sorting) |
| 2 | Core interview patterns (two pointers, sliding window, binary search, stack, BFS/DFS) |
| 3 | Intermediate (DP basics, heaps, DSU, tries, topological sort, Dijkstra) |
| 4 | Advanced (segment tree, bitmask DP, tree DP, SCC, string algorithms) |
| 5 | Contest level (flows, suffix structures, FFT, convex hull trick, centroid decomposition) |

### 8.5 Notation in the catalogue

`LC n` = LeetCode problem number. `CF` = Codeforces. `CSES` = CSES Problem Set (names given). `GFG` = GeeksforGeeks. `(P)` = LeetCode premium. `(orig)` = an original problem written for this learner, kept as a fixture. Problem numbers are starting points for reference checks in section 12.

---

## 9. Taxonomy catalogue

Domains:

| ID | Domain |
|---|---|
| D0 `FND` | Foundations and meta-skills |
| D1 `ARR` | Arrays, hashing and linear techniques |
| D2 `SRC` | Search, ordering and optimization paradigms |
| D3 `DP` | Dynamic programming |
| D4 `DS` | Data-structure patterns |
| D5 `GRA` | Graphs |
| D6 `MAT` | Math, number theory, combinatorics, geometry, bits, games |
| D7 `STR` | Strings |
| D8 `QRY` | Query, offline and advanced structure techniques |
| D9 `TRK` | Optional tracks (SQL, concurrency, shell, JS, pandas) |

---

### D0. FND: Foundations and meta-skills

These are not "problems" but they are tested and they cause most lost marks.

| ID | Pattern | Sub-patterns | Signals / notes |
|---|---|---|---|
| `FND.CX` | Complexity and constraint reading | constraint to complexity table; amortized analysis; recurrences and the master theorem; space and recursion depth; fast I/O | "n up to 1e5" means O(n log n) at most; "n up to 20" means exponential allowed (section 10.2) |
| `FND.BF` | Brute force skeletons | nested loops; subset enumeration; permutation enumeration; enumerate-the-answer; brute force as a checker | Always write the brute force in one sentence first |
| `FND.PRF` | Proof and invariants | exchange argument; loop invariant; induction; monotonicity; pigeonhole; symmetry; potential function | Needed to trust a greedy or a two-pointer move |
| `FND.SIM` | Simulation and implementation | direct simulation; state machines; clocks, calendars and unit conversion; string/number formatting; game rules | LC `simulation`, CF `implementation` |
| `FND.TST` | Testing and edge cases | stress testing against brute force; edge-case checklist (empty, single, all equal, duplicates, negatives, max size, overflow); boundary words (`<` vs `<=`) | Most "wrong answer" bugs are boundary bugs |
| `FND.LNG` | Language and runtime pitfalls | integer overflow; 32 vs 64 bit; modulo of negatives; floating point; recursion limits; mutable defaults; string immutability cost; hash ordering; stable sorting | Per language: C++, Python, JavaScript, Java |

---

### D1. ARR: Arrays, hashing and linear techniques

#### ARR.AH: Arrays and hashing
**Kind:** technique | **Tier:** 1 | **Signals:** "duplicate", "frequency", "anagram", "pair with sum", "group by", "first non-repeating", "count of"
**Brute to optimal:** nested loops O(n^2) become one pass with a hash map O(n).

| ID | Sub-pattern | Idea | Canonical | Trap |
|---|---|---|---|---|
| `ARR.AH.1` | Frequency map / counting | count occurrences, then query | LC 242, 347, 169, 451 | map vs fixed array when range is small |
| `ARR.AH.2` | Hash set membership | dedupe and O(1) existence | LC 217, 128, 349 | forgetting to start sequences only at their beginning (128) |
| `ARR.AH.3` | Complement lookup | store seen values, look up target - x | LC 1, 454, 560 (see PS) | sorted input suggests two pointers instead |
| `ARR.AH.4` | Group by canonical key | sorted string, count tuple, normalized form | LC 49, 205, 290 | mutable keys; collisions of naive keys |
| `ARR.AH.5` | Index as hash | values in 1..n used as indices | LC 448, 442, 41 (see ARR.CS) | modifying input may be disallowed |
| `ARR.AH.6` | Structural hashing | encode board/state as set keys | LC 36, 271 (P), 706 | key encoding ambiguity |
| `ARR.AH.7` | Bucket by frequency | array of buckets indexed by count | LC 347, 451 | k > distinct count |
| `ARR.AH.8` | Hash map of lists / multimap | value to all indices | LC 380, 381, 981 | stale entries after deletes |

Tags: LC `array`, `hash-table`, `counting`; NeetCode Arrays and Hashing; Striver Step 1.6 Hashing, Step 3.

#### ARR.TP: Two pointers
**Kind:** technique | **Tier:** 2 | **Signals:** sorted array, "pair/triplet", "in place", "remove duplicates", "merge", "palindrome", "closest sum"

| ID | Sub-pattern | Idea | Canonical | Trap |
|---|---|---|---|---|
| `ARR.TP.1` | Opposite ends on sorted data | move the pointer that cannot improve | LC 167, 125, 11, 15, 16, 18 | skipping duplicates in k-sum |
| `ARR.TP.2` | Same-direction read/write | slow writes, fast reads | LC 26, 27, 283, 80 | off-by-one on returned length |
| `ARR.TP.3` | Partition / Dutch flag | three regions with invariants | LC 75, 905, 922 | swapping with the wrong pointer when value is 2 |
| `ARR.TP.4` | Merge two sorted sequences | advance the smaller | LC 88 (fill from back), 977, 21 | overwriting unread data when merging in place |
| `ARR.TP.5` | Subsequence matching | pointer per sequence | LC 392, 524 | not resetting after mismatch |
| `ARR.TP.6` | Bounded by both sides | water held = min(left max, right max) - h | LC 42, 11 | moving the larger side |
| `ARR.TP.7` | Palindrome with one skip | on mismatch try skipping either side | LC 680, 125 | trying only one skip |
| `ARR.TP.8` | Pointers on two arrays | intersection by sorted walk | LC 349, 350, 986 | duplicate handling |
| `ARR.TP.9` | K-sum reduction | fix k-2 elements, two pointers inside | LC 15, 18, 923 | overflow in sums |

Tags: LC `two-pointers`; CF `two pointers`; NeetCode Two Pointers; Striver Step 10; Grokking Two Pointers.

#### ARR.FS: Fast and slow pointers
**Kind:** technique | **Tier:** 2 | **Signals:** "cycle", "middle of list", "kth from end", "happy number", "duplicate in 1..n"

| ID | Sub-pattern | Canonical | Trap |
|---|---|---|---|
| `ARR.FS.1` | Cycle detection | LC 141 | confusing node equality with value equality |
| `ARR.FS.2` | Cycle entry point (Floyd phase 2) | LC 142, 287 | not resetting one pointer to the head |
| `ARR.FS.3` | Middle of list | LC 876, 234, 143 | even length: which middle |
| `ARR.FS.4` | Kth from end with gap | LC 19 | removing the head node (use a dummy) |
| `ARR.FS.5` | Functional-graph cycles on arrays/numbers | LC 202, 457 | integer overflow in digit sums |

Reference: cp-algorithms "Tortoise and Hare Algorithm". Tags: LC `linked-list`, `two-pointers`; Grokking Fast and Slow.

#### ARR.SW: Sliding window
**Kind:** technique | **Tier:** 2 | **Signals:** "contiguous subarray/substring", "longest/shortest/at most K/exactly K/count", fixed size K, circular wrap
**Brute to optimal:** all (l, r) pairs O(n^2) or O(n^3) become O(n) because validity is monotone in the window.

| ID | Sub-pattern | Idea | Canonical | Trap |
|---|---|---|---|---|
| `ARR.SW.1` | Fixed size window | add new, drop old | LC 643, 1456, 1343, 567, 438 | forgetting the first window |
| `ARR.SW.2` | Variable, longest valid | expand always, shrink while invalid | LC 3, 904, 424, 1004, 1493, 2024, 1695, 340 (P), 159 (P) | shrink with `while`, not `if` |
| `ARR.SW.3` | Variable, shortest valid | shrink while still valid | LC 209, 76, 1658 (reframed) | recording length before shrinking finishes |
| `ARR.SW.4` | Counting subarrays | exactly K = atMost(K) - atMost(K-1); count windows ending at r | LC 713, 930, 1248, 992, 1358 | K = 0 edge case |
| `ARR.SW.5` | Window with need/have counters | track how many requirements are satisfied | LC 76, 567, 438, 30 | updating the satisfied count on both add and remove |
| `ARR.SW.6` | Window with monotonic deque | max/min of window in O(1) | LC 239, 1438, 1696 | storing indices vs values |
| `ARR.SW.7` | Window with ordered structure | median or nearest value in window | LC 480, 220 | lazy deletion bugs |
| `ARR.SW.8` | Circular window | index modulo n, or double the array | LC 2134, 918, 1423 (reframed) | K = n makes size ambiguous if sized from l and r |
| `ARR.SW.9` | Multi-constraint window | several rules at once; shrink until all hold | (orig) Spike Control | `<` vs `<=`; shrinking to an empty window |
| `ARR.SW.10` | Frequency-tracking fixed window | maintain a derived count (for example "types with frequency exactly 2") by before/after checks | (orig) Duplicate Pairs | checking the element `l` moved to instead of the one that left |
| `ARR.SW.T` | **Trap: looks like a window, is not** | negatives or non-monotone validity | LC 560 (prefix + hashmap), 862 (prefix + deque) | assuming "expand then shrink" works |

Tags: LC `sliding-window`; CF `two pointers`; NeetCode Sliding Window; Striver Step 10; Grokking Sliding Window.

#### ARR.PS: Prefix sums, difference arrays, sweeps
**Kind:** technique | **Tier:** 2 | **Signals:** "range sum", "subarray sum equals", "number of subarrays divisible by", "range update then query", "XOR of range"

| ID | Sub-pattern | Idea | Canonical | Trap |
|---|---|---|---|---|
| `ARR.PS.1` | 1D prefix sums | sum(l..r) = P[r+1] - P[l] | LC 303, 724 | off-by-one indexing |
| `ARR.PS.2` | Prefix + hash map | count prior prefixes equal to P - K | LC 560, 525, 523, 974 | seed the map with prefix 0; negative modulo |
| `ARR.PS.3` | 2D prefix sums | inclusion-exclusion of rectangles | LC 304, 1314 | 1-based padding |
| `ARR.PS.4` | Difference array | range add in O(1), rebuild by prefix | LC 1094, 1109, 370 (P) | end index + 1 overflow |
| `ARR.PS.5` | Prefix XOR | XOR of range = Px[r+1] ^ Px[l] | LC 1442, 1310 | confusing with sum |
| `ARR.PS.6` | Prefix/suffix aggregates | product, max, min from both sides | LC 238, 42, 135 | division by zero in product |
| `ARR.PS.7` | Prefix parity / bitmask state | state mask as prefix key | LC 1371 | mask width |
| `ARR.PS.8` | Prefix + binary search | weighted random, first index with sum >= x | LC 528 | duplicates in prefix |
| `ARR.PS.9` | Prefix min/max for pair optimization | best earlier value so far | LC 121, 1014 | using future data |

Tags: LC `prefix-sum`; NeetCode Arrays and Hashing; CSES Static Range Sum Queries, Subarray Sums I/II, Subarray Divisibility; AtCoder many ABC problems.

#### ARR.KD: Kadane and subarray optimization
**Tier:** 2 | **Signals:** "maximum sum subarray", "best contiguous", "maximum product", "circular"

| ID | Sub-pattern | Canonical | Trap |
|---|---|---|---|
| `ARR.KD.1` | Max subarray | LC 53 | all-negative arrays |
| `ARR.KD.2` | Circular max subarray | LC 918 | total minus min-subarray fails when all negative |
| `ARR.KD.3` | Max product (track min and max) | LC 152 | zeros reset the run |
| `ARR.KD.4` | With one deletion/skip | LC 1186 | two-state DP |
| `ARR.KD.5` | 2D Kadane over row pairs | LC 363, 1074 | O(rows^2 * cols) cost |
| `ARR.KD.6` | Best buy/sell (single transaction) | LC 121 | selling before buying |

CSES: Maximum Subarray Sum II (with length bounds, uses deque + prefix sums).

#### ARR.CS: Cyclic sort and in-place index tricks
**Tier:** 2 | **Signals:** "numbers in range 1..n", "missing", "duplicate", "O(1) extra space", "first missing positive"

| ID | Sub-pattern | Canonical | Trap |
|---|---|---|---|
| `ARR.CS.1` | Swap each value into its index | LC 268, 448, 442, 41 | infinite loop on duplicates |
| `ARR.CS.2` | Sign marking | LC 442, 448 | reading abs() |
| `ARR.CS.3` | Duplicate + missing pair | LC 645 | confusing which is which |
| `ARR.CS.4` | XOR / sum identities | LC 136, 268, 260 | overflow in sums |

Tags: Grokking Cyclic Sort; Striver Arrays hard.

#### ARR.SO: Sorting-based patterns
**Tier:** 1 to 2 | **Signals:** "sort then...", "largest number", "closest pair", "k-th", "custom order", "intervals" (see SRC.IV)

| ID | Sub-pattern | Canonical |
|---|---|---|
| `ARR.SO.1` | Sort then scan adjacent | LC 56, 164, 976 |
| `ARR.SO.2` | Custom comparator | LC 179, 937, 406 |
| `ARR.SO.3` | Counting / bucket / radix | LC 347, 451, 164, 75 |
| `ARR.SO.4` | Merge sort for counting inversions | LC 315, 493, 327 (also `QRY`) |
| `ARR.SO.5` | Quickselect | LC 215, 973 |
| `ARR.SO.6` | Sort by one key then heap/ordered set | LC 253, 1353, 435 |
| `ARR.SO.7` | Sorting algorithms themselves | selection, bubble, insertion, merge, quick, heap, counting, radix, bucket, shell (Striver Step 2) |

CSES Sorting and Searching: Distinct Numbers, Apartments, Ferris Wheel, Concert Tickets, Restaurant Customers, Movie Festival, Sum of Two Values.

#### ARR.MS: Monotonic stack and queue
**Tier:** 3 | **Signals:** "next greater/smaller", "span", "histogram", "sum of subarray minimums", "remove k digits for smallest", "sliding window maximum"

| ID | Sub-pattern | Canonical | Trap |
|---|---|---|---|
| `ARR.MS.1` | Next greater / smaller element | LC 496, 503, 739, 901 | strict vs non-strict with duplicates |
| `ARR.MS.2` | Largest rectangle in histogram | LC 84, 85 | sentinel bars |
| `ARR.MS.3` | Contribution of each element | LC 907, 2104 | double counting equal values (left strict, right non-strict) |
| `ARR.MS.4` | Lexicographic greedy with stack | LC 402, 316, 1081, 321 | needing future counts |
| `ARR.MS.5` | Trapping water (stack version) | LC 42 | width computation |
| `ARR.MS.6` | Sliding window extremum (deque) | LC 239, 1438 | expiring out-of-window indices |
| `ARR.MS.7` | Collision / merging stack | LC 735, 853 | simultaneous destruction |
| `ARR.MS.8` | 132 pattern and similar | LC 456 | scanning direction |

Tags: LC `monotonic-stack`, `monotonic-queue`; NeetCode Stack; Striver Step 9 Lecture 3; Grokking Monotonic Stack.

#### ARR.ST: Stack applications
| ID | Sub-pattern | Canonical |
|---|---|---|
| `ARR.ST.1` | Bracket matching | LC 20, 32, 678, 1249 |
| `ARR.ST.2` | Expression evaluation (RPN, infix) | LC 150, 224, 227 |
| `ARR.ST.3` | Nested decode / parse | LC 394, 726, 71 |
| `ARR.ST.4` | Undo / simulation | LC 682, 844 |
| `ARR.ST.5` | Iterative DFS with explicit stack | LC 94, 144, 145, 341 |
| `ARR.ST.6` | Min/max/frequency stack design | LC 155, 895, 716 (P) |
| `ARR.ST.7` | Queue via stacks and reverse | LC 232, 225 |
| `ARR.ST.8` | Prefix, infix, postfix conversion | Striver Step 9 Lecture 2; cp-algorithms Expression parsing |

#### ARR.QD: Queue and deque
`ARR.QD.1` circular queue and deque design (LC 622, 641); `ARR.QD.2` rolling window of recent events (LC 933, 346 (P)); `ARR.QD.3` Josephus-style elimination (LC 1823, cp-algorithms Josephus problem; CSES Josephus Problem I and II); `ARR.QD.4` queue simulation (LC 621). BFS queues live under `GRA`.

#### ARR.MX: Matrix techniques
| ID | Sub-pattern | Canonical |
|---|---|---|
| `ARR.MX.1` | Traversals (spiral, diagonal, zigzag) | LC 54, 59, 498 |
| `ARR.MX.2` | In-place transforms (rotate, zero rows, state encoding) | LC 48, 73, 289 |
| `ARR.MX.3` | Search in sorted matrix | LC 74, 240, 378 |
| `ARR.MX.4` | Layer / boundary peeling | LC 1914, 1861 |
| `ARR.MX.5` | Matrix as graph (islands, flood fill) | see `GRA.DF`, `GRA.BF` |
| `ARR.MX.6` | Matrix DP | see `DP.GD` |

Tags: LC `matrix`; Grokking "Island (Matrix Traversal)".

---

### D2. SRC: Search, ordering and optimization paradigms

#### SRC.BS: Binary search
**Tier:** 2 | **Signals:** sorted or monotone structure, "minimum possible maximum", "maximum possible minimum", "smallest x such that", "k-th smallest", O(log n) requested
**Core idea:** binary search works on any **monotone predicate**, not only sorted arrays.

| ID | Sub-pattern | Canonical | Trap |
|---|---|---|---|
| `SRC.BS.1` | Classic search / insert position | LC 704, 35 | `mid = l + (r - l) / 2` |
| `SRC.BS.2` | First/last occurrence, lower/upper bound | LC 34, 278 | infinite loop on `l = mid` |
| `SRC.BS.3` | Rotated or modified arrays | LC 33, 81, 153, 154 | duplicates break the half test (81) |
| `SRC.BS.4` | Peak / mountain | LC 162, 852 | comparing with the right neighbour |
| `SRC.BS.5` | Sorted 2D matrix | LC 74, 240 | row/column index mapping |
| `SRC.BS.6` | Answer space: minimize the maximum | LC 410, 875, 1011, 1482, 1760 | feasibility check must be monotone |
| `SRC.BS.7` | Answer space: maximize the minimum | LC 1552; SPOJ AGGRCOW | direction of the predicate |
| `SRC.BS.8` | Answer space: k-th smallest | LC 378, 719, 668, 786 | counting function correctness |
| `SRC.BS.9` | Real-valued search and precision | LC 69 (integer form); LC 774 (P) | fixed iterations instead of epsilon |
| `SRC.BS.10` | Binary search over a data structure | LC 981, 1146, 528 | version/timestamp ordering |
| `SRC.BS.11` | Partition-based (median of two arrays) | LC 4 | edge partitions at 0 and n |
| `SRC.BS.12` | Binary search + greedy check | LC 1011, 1482, 2187 | check function complexity |
| `SRC.BS.13` | Parallel / offline binary search | see `QRY.PB` | |

Tags: LC `binary-search`; CF `binary search`; NeetCode Binary Search; Striver Step 4 (1D, on answers, 2D); cp-algorithms Numerical Methods/Binary Search.

#### SRC.TS: Ternary search and unimodal optimization
Sub-patterns: `SRC.TS.1` integer ternary on a unimodal function; `SRC.TS.2` real-valued ternary; `SRC.TS.3` binary search on the discrete derivative (compare f(m) and f(m+1)); `SRC.TS.4` convex cost minimization. CF tag `ternary search`; cp-algorithms Ternary Search. Trap: plateaus break strict unimodality.

#### SRC.GR: Greedy
**Tier:** 2 to 3 | **Signals:** "minimum number of", "maximum number of", "schedule", "cover", "assign", "earliest/latest", sorted by a key
**Proof habit:** always state the exchange argument; if you cannot, try a small counterexample, then consider DP.

| ID | Sub-pattern | Idea | Canonical | Trap |
|---|---|---|---|---|
| `SRC.GR.1` | Interval scheduling (earliest finish) | pick the activity that ends first | LC 435, 452; CSES Movie Festival; GFG N Meetings | sorting by start instead of end |
| `SRC.GR.2` | Interval stabbing / minimum points to hit all ranges | sort by right end; place the point as far right as allowed | LC 452; (orig) Hill Emergency Posts | forgetting restricted positions |
| `SRC.GR.3` | Jump / reach / coverage | track farthest reachable | LC 55, 45, 1326, 1024, 134 | confusing steps with jumps |
| `SRC.GR.4` | Sort by key with exchange argument | adjacent swap does not improve | LC 179, 406, 455, 881, 1029 | wrong comparator transitivity |
| `SRC.GR.5` | Greedy with a heap | always take the best available, revise later | LC 621, 767, 502, 1642, 1353, 871 | heap order (min vs max) |
| `SRC.GR.6` | Two-pass greedy | left pass then right pass | LC 135 | taking max of both passes |
| `SRC.GR.7` | Lexicographic greedy on strings | choose smallest feasible character | LC 402, 316, 1081, 763, 738 | needing last-occurrence tables |
| `SRC.GR.8` | Constructive matching | pair smallest with largest, etc. | LC 860, 561, 1005, 1710 | tie-breaking |
| `SRC.GR.9` | Huffman / merge costs | always merge the two smallest | LC 1167 (P); Huffman coding | |
| `SRC.GR.10` | Scheduling with deadlines/penalties | latest-slot or heap of durations | LC 630; GFG Job Sequencing; cp-algorithms Schedules | |
| `SRC.GR.11` | Fractional knapsack | sort by value/weight | GFG Fractional Knapsack | confusing with 0/1 knapsack (DP) |
| `SRC.GR.12` | Greedy on frequencies | most frequent first | LC 621, 1647, 767 | |
| `SRC.GR.T` | **Trap: greedy fails, need DP** | coin change with arbitrary coins | LC 322 | |

Tags: LC `greedy`; CF `greedy`, `schedules`; NeetCode Greedy; Striver Step 12; cp-algorithms Schedules.

#### SRC.IV: Intervals
**Tier:** 2 | **Signals:** pairs [start, end], "overlap", "merge", "meeting rooms", "calendar", "insert", "coverage", "skyline"

| ID | Sub-pattern | Canonical |
|---|---|---|
| `SRC.IV.1` | Merge overlapping | LC 56 |
| `SRC.IV.2` | Insert into sorted intervals | LC 57 |
| `SRC.IV.3` | Intersection of two interval lists | LC 986 |
| `SRC.IV.4` | Maximum overlap / minimum rooms (heap or sweep) | LC 253 (P), 252 (P), 2406 |
| `SRC.IV.5` | Sweep line with events | LC 218, 731, 732 |
| `SRC.IV.6` | Remove minimum intervals / minimum arrows | LC 435, 452 |
| `SRC.IV.7` | Cover a range with the fewest intervals | LC 1326, 1024 |
| `SRC.IV.8` | Offline "smallest interval containing q" | LC 1851 |
| `SRC.IV.9` | Interval + DP (weighted scheduling) | LC 1235, 2008 |
| `SRC.IV.10` | Union length / area | LC 850; cp-algorithms Length of the union of segments |

Tags: LC `line-sweep`, `sorting`, `heap-priority-queue`; NeetCode Intervals; Grokking Merge Intervals.

#### SRC.DC: Divide and conquer
`SRC.DC.1` merge sort counting (LC 315, 493); `SRC.DC.2` partition / quickselect (LC 215); `SRC.DC.3` recursion on structure (LC 95, 105, 108); `SRC.DC.4` split-and-combine arrays (LC 53 D&C form, 169, 241, 932); `SRC.DC.5` D&C on the answer with a check (LC 395); `SRC.DC.6` closest pair, skyline merge (LC 218); `SRC.DC.7` FFT / Karatsuba / Strassen (CF `fft`, `divide and conquer`); `SRC.DC.8` D&C optimization for DP and CDQ offline (see `DP.OP`, `QRY.CD`). Tags: LC `divide-and-conquer`; CF `divide and conquer`.

#### SRC.BT: Backtracking
**Tier:** 3 | **Signals:** "all possible", "generate all", "count arrangements" with small n, "place", "partition", "word search"

| ID | Sub-pattern | Canonical | Trap |
|---|---|---|---|
| `SRC.BT.1` | Subsets / power set | LC 78, 90 | duplicate handling (sort + skip) |
| `SRC.BT.2` | Permutations | LC 46, 47 | used array vs swap approach |
| `SRC.BT.3` | Combinations and combination sum | LC 77, 39, 40, 216 | reuse vs no reuse; start index |
| `SRC.BT.4` | Constraint satisfaction | LC 51, 52, 37 | pruning order |
| `SRC.BT.5` | String partition / segmentation | LC 131, 93, 140, 282 | operator precedence (282) |
| `SRC.BT.6` | Grid path search | LC 79, 212, 980 | restoring visited state |
| `SRC.BT.7` | Generate valid structures | LC 22, 17, 301, 784 | pruning with counters |
| `SRC.BT.8` | Partition into k groups | LC 698, 473, 1723 | symmetry pruning; alternative is bitmask DP |
| `SRC.BT.9` | Pruning toolbox | sort, bounds, memoization, ordering heuristics, symmetry breaking | |
| `SRC.BT.10` | Backtracking with memo (bridge to DP) | LC 139, 140 | |

Tags: LC `backtracking`; NeetCode Backtracking; Striver Step 7 (Recursion: subsequences, combos); Grokking Subsets and Backtracking.

#### SRC.BF: Enumeration, search and construction beyond the basics
| ID | Sub-pattern | Canonical / source |
|---|---|---|
| `SRC.BF.1` | Meet in the middle | LC 1755, 805; CF `meet-in-the-middle` |
| `SRC.BF.2` | Bitmask enumeration for n <= 20 | LC 78 (bitmask form), 1125 |
| `SRC.BF.3` | Enumerate one variable, solve the rest | LC 1, 454; CF `brute force` |
| `SRC.BF.4` | Randomization (random pivot, random base hash, random sampling) | LC 384, 398, 528; LC tags `randomized`, `reservoir-sampling`, `rejection-sampling` |
| `SRC.BF.5` | Heuristic search (hill climbing, simulated annealing) | cp-algorithms Simulated Annealing |
| `SRC.BF.6` | Informed search (A*, IDA*) | LC 773 |
| `SRC.BF.7` | Constructive algorithms | CF `constructive algorithms`; LC 667, 932 |
| `SRC.BF.8` | Brainteasers and ad-hoc | LC 292, 319; LC tag `brainteaser` |

---

### D3. DP: Dynamic programming

**Tier:** 3 to 5 | **Signals:** "number of ways", "minimum/maximum cost", "can we reach/partition", overlapping choices, optimal substructure, constraints around n <= 5000 or n * W <= 1e7
**Universal routine (store this on the DP pattern page):**
1. Write the brute force recursion. 2. Name the **state** (what must be remembered). 3. Write the **transition**. 4. Set **base cases**. 5. Choose **order** (top-down memo or bottom-up). 6. Reduce **space** (rolling array). 7. Check whether a **greedy or data structure** removes a dimension.
**State-design checklist:** index, remaining capacity, last choice, mask, flag (bought/sold, tight bound), parity, count so far.

| ID | Pattern | Sub-patterns (IDs `.1`, `.2`, ...) | Canonical | Trap |
|---|---|---|---|---|
| `DP.LN` | Linear / 1D | `.1` Fibonacci-style (LC 70, 746, 509); `.2` house robber family (LC 198, 213, 740); `.3` decode ways / counting strings (LC 91); `.4` word break and partition feasibility (LC 139); `.5` max product / sign-tracking (LC 152); `.6` integer break, ugly numbers (LC 343, 264); `.7` min-cost with k-step jumps (LC 1696 with deque) | see list | circular constraint needs two runs (213) |
| `DP.GD` | Grid / 2D path | `.1` unique paths and obstacles (LC 62, 63); `.2` min path sum, triangle (LC 64, 120); `.3` maximal square/rectangle (LC 221, 85); `.4` dungeon game (reverse DP, LC 174); `.5` two-walker DP (LC 741); `.6` falling path (LC 931) | | direction of iteration (reverse for 174) |
| `DP.KN` | Knapsack family | `.1` 0/1 knapsack; `.2` subset sum and partition equal (LC 416); `.3` target sum (LC 494); `.4` unbounded / coin change min (LC 322); `.5` coin change ways (LC 518); `.6` combination sum IV order matters (LC 377); `.7` multi-dimension (LC 474); `.8` bounded knapsack with binary splitting; `.9` group knapsack; `.10` perfect squares (LC 279) | CSES Dice Combinations, Minimizing Coins | loop order decides combinations vs permutations (518 vs 377); iterate capacity downward for 0/1 in 1D |
| `DP.SQ` | Two-sequence DP | `.1` LCS (LC 1143); `.2` edit distance (LC 72); `.3` distinct subsequences (LC 115); `.4` interleaving strings (LC 97); `.5` regex / wildcard matching (LC 10, 44); `.6` shortest common supersequence; `.7` delete operations (LC 583) | | base rows for empty strings |
| `DP.LS` | Longest increasing subsequence | `.1` O(n^2) LIS (LC 300); `.2` O(n log n) with patience tails; `.3` count LIS (LC 673); `.4` Russian doll (LC 354); `.5` largest divisible subset (LC 368); `.6` bitonic and LIS with data structure (LC 2407) | | sort tie-break for 354 (descending second key) |
| `DP.IN` | Interval DP | `.1` burst balloons (LC 312); `.2` matrix-chain multiplication; `.3` palindromic substrings/partition (LC 516, 647, 132); `.4` min cost to cut a stick (LC 1547); `.5` triangulation (LC 1039); `.6` stone merging (LC 1000); `.7` strange printer / remove boxes (LC 664, 546) | | iterate by length, not by start |
| `DP.TR` | Tree DP | `.1` rob on tree (LC 337); `.2` diameter and max path sum (LC 543, 124); `.3` subtree knapsack; `.4` rerooting (sum of distances); `.5` tree matching / independent set; `.6` camera placement (LC 968) | | double counting in rerooting |
| `DP.BM` | Bitmask DP | `.1` travelling salesman (LC 847, 943); `.2` assignment / team selection (LC 1125); `.3` game on subsets (LC 464); `.4` SOS DP (subset sums); `.5` broken-profile / tiling DP (cp-algorithms Parquet); `.6` partition into k groups (LC 698, 1723) | CSES Counting Tilings | memory 2^n * n |
| `DP.DG` | Digit DP | `.1` count numbers <= N with property (LC 233, 902, 2376); `.2` tight / leading-zero / mask states; CSES Counting Numbers | | leading zeros |
| `DP.ST` | State-machine DP | `.1` stock buy/sell with cooldown/fee/k transactions (LC 121-123, 188, 309, 714); `.2` automaton DP (KMP automaton); `.3` paint house / ticket cost (LC 983) | | k larger than n/2 |
| `DP.PB` | Probability / expectation DP | `.1` dice and random walks (LC 837, 688); `.2` linearity of expectation; `.3` game win probability (LC 1230) | | float precision |
| `DP.CN` | Counting DP (mod 1e9+7) | `.1` paths and tilings (LC 790, 1220); `.2` Catalan structures (LC 96); `.3` partitions and compositions; `.4` inclusion-exclusion in DP | | modulo of negatives; overflow before mod |
| `DP.PT` | Partition / split DP | `.1` split array largest sum (LC 410, also BS); `.2` palindrome partition min cuts (LC 132); `.3` partition array for max sum (LC 1043); CSES Array Division | | |
| `DP.GM` | Game DP / minimax | `.1` predict the winner (LC 486); `.2` stone game family (LC 877, 1140); `.3` can-I-win (LC 464); `.4` Sprague-Grundy (see `MAT.GT`) | | |
| `DP.DG2` | DP on DAG / topological order | `.1` longest path in DAG; `.2` count paths; `.3` CSES Longest Flight Route, Game Routes | | |
| `DP.OP` | DP optimizations | `.1` prefix-sum optimization; `.2` monotonic deque optimization (LC 1696, 1425); `.3` convex hull trick and Li Chao tree; `.4` divide-and-conquer optimization; `.5` Knuth optimization; `.6` bitset optimization; `.7` Aliens trick (lambda optimization); `.8` slope trick; `.9` matrix exponentiation for linear recurrences; `.10` SOS DP | cp-algorithms D&C DP, Knuth, Convex hull trick | needs monotone opt or convexity proof |
| `DP.CT` | Circular and cyclic DP | `.1` rob circular (LC 213); `.2` circular subarray (LC 918); `.3` break the cycle by fixing a point | | |
| `DP.SO` | Space and speed optimization | rolling arrays, in-place update order, memo vs tabulation, state compression | | iterating the wrong direction corrupts state |
| `DP.TD` | Memoized recursion technique | top-down with cache, recursion limits, converting to iterative | LC 139, 140, 494 | key must capture the full state |

Extra DP references: CSES Dynamic Programming section (Dice Combinations, Minimizing Coins, Coin Combinations I/II, Removing Digits, Grid Paths, Book Shop, Array Description, Counting Towers, Edit Distance, Longest Common Subsequence, Rectangle Cutting, Money Sums, Removal Game, Two Sets II, Mountain Range, Increasing Subsequence, Projects, Elevator Rides, Counting Tilings, Counting Numbers; `VERIFY` the exact list); cp-algorithms Dynamic Programming section; Striver Step 16 (DP intro, 1D, 2D/3D, subsequences, strings, stocks, LIS, MCM/partition, squares); NeetCode 1-D DP and 2-D DP. LC tags: `dynamic-programming`, `memoization`, `bitmask`.

---

### D4. DS: Data-structure patterns

#### DS.LL: Linked lists
**Tier:** 2 | **Signals:** "in place", "reverse", "merge", "reorder", "cycle", "remove nth", "copy with random pointer"
`DS.LL.1` reversal (whole, range, k-group: LC 206, 92, 25, 24); `DS.LL.2` merge sorted lists, merge k lists (LC 21, 23); `DS.LL.3` runner techniques (see `ARR.FS`); `DS.LL.4` reorder and partition (LC 143, 86, 328, 61); `DS.LL.5` dummy-node technique (LC 82, 83, 19); `DS.LL.6` copy with random pointer (LC 138); `DS.LL.7` add numbers (LC 2, 445); `DS.LL.8` intersection (LC 160); `DS.LL.9` sort list (LC 148, merge sort); `DS.LL.10` doubly-linked list design (LC 146 LRU, 430); `DS.LL.11` flatten multilevel (LC 430). Traps: losing the next pointer before relinking; off-by-one on the head. Tags: LC `linked-list`, `doubly-linked-list`; Striver Step 6; Grokking In-place Reversal of a Linked List.

#### DS.TR: Binary trees
**Tier:** 2 to 3 | **Signals:** "tree", "root", "path sum", "ancestor", "level", "serialize", "balanced"

| ID | Sub-pattern | Canonical | Trap |
|---|---|---|---|
| `DS.TR.1` | DFS traversals (pre/in/post), recursive and iterative | LC 94, 144, 145 | |
| `DS.TR.2` | BFS level order variants | LC 102, 103, 199 | tracking level boundaries |
| `DS.TR.3` | Return-value recursion (height, diameter, balanced) | LC 104, 110, 543 | returning two things |
| `DS.TR.4` | Path sums (root-to-leaf, any path, prefix sums on paths) | LC 112, 113, 437, 124 | negative values; global max variable |
| `DS.TR.5` | LCA | LC 235, 236 | node absent from tree |
| `DS.TR.6` | Construct from traversals | LC 105, 106, 889 | index map for O(n) |
| `DS.TR.7` | Serialize / deserialize | LC 297 | null markers |
| `DS.TR.8` | Views and boundary (left/right/top/vertical) | LC 199, 987 | ties in coordinates |
| `DS.TR.9` | Symmetry, same-tree, subtree | LC 100, 101, 572, 652 | null handling |
| `DS.TR.10` | Modify structure (invert, flatten, connect next pointers) | LC 226, 114, 116 | |
| `DS.TR.11` | Distance-k and parent pointers | LC 863 | |
| `DS.TR.12` | Delete nodes / forest | LC 1110 | |
| `DS.TR.13` | Morris traversal (O(1) space) | | restoring threads |
| `DS.TR.14` | Tree to graph conversion | LC 863, 2385 | |

Tags: LC `tree`, `binary-tree`, `depth-first-search`, `breadth-first-search`; NeetCode Trees; Striver Step 13; Grokking Tree DFS and Tree BFS; CSES Tree Algorithms (Subordinates, Tree Matching, Tree Diameter, Tree Distances I/II, Company Queries I/II, Distance Queries, Counting Paths, Subtree Queries, Path Queries I/II, Distinct Colors, `VERIFY`).

#### DS.BST: Binary search trees
`DS.BST.1` validate (LC 98); `DS.BST.2` kth smallest, inorder successor, iterator (LC 230, 173); `DS.BST.3` insert/delete (LC 701, 450); `DS.BST.4` build from sorted array/list, from preorder (LC 108, 109, 1008); `DS.BST.5` range queries and two-sum in BST (LC 938, 653); `DS.BST.6` recover swapped nodes (LC 99); `DS.BST.7` count BSTs (LC 96, 95); `DS.BST.8` balancing trees (AVL, red-black, treap: cp-algorithms Treap). Tags: LC `binary-search-tree`; Striver Step 14.

#### DS.TRIE: Tries
`DS.TRIE.1` insert/search/prefix (LC 208); `DS.TRIE.2` wildcard search (LC 211); `DS.TRIE.3` trie + backtracking on grids (LC 212); `DS.TRIE.4` autocomplete and top suggestions (LC 1268, 642 (P)); `DS.TRIE.5` replace words / longest word (LC 648, 720); `DS.TRIE.6` XOR trie (LC 421); `DS.TRIE.7` prefix and suffix search (LC 745); `DS.TRIE.8` stream of characters, Aho-Corasick (LC 1032; cp-algorithms Aho-Corasick); `DS.TRIE.9` count words by prefix (LC 677). Tags: LC `trie`; NeetCode Tries; Striver Step 17.

#### DS.HP: Heap / priority queue
**Tier:** 3 | **Signals:** "k largest/smallest", "k-th", "median of stream", "merge k sorted", "schedule", "closest k", "repeatedly take the best"

| ID | Sub-pattern | Canonical | Trap |
|---|---|---|---|
| `DS.HP.1` | Top K elements (size-k heap) | LC 215, 347, 973 | heap type (min-heap for k largest) |
| `DS.HP.2` | K-way merge | LC 23, 378, 373, 632 | pushing next from the same list |
| `DS.HP.3` | Two heaps (running median, sliding median) | LC 295, 480 | rebalancing after each insert |
| `DS.HP.4` | Scheduling and greedy with heap | LC 621, 253, 1353, 502, 871 | |
| `DS.HP.5` | Heap + hashmap, lazy deletion | LC 355, 480 | stale entries |
| `DS.HP.6` | Dijkstra-style relaxation | see `GRA.SP` | |
| `DS.HP.7` | Event simulation | LC 1834, 1229 | |
| `DS.HP.8` | Heap sort / build-heap complexity | | O(n) build |
| `DS.HP.9` | Custom priority comparators / tuples | LC 692, 767 | |

Tags: LC `heap-priority-queue`; NeetCode Heap; Striver Step 11; Grokking Top K, Two Heaps, K-way Merge.

#### DS.UF: Disjoint set union
`DS.UF.1` connectivity and components count (LC 547, 323 (P)); `DS.UF.2` redundant connection / cycle detection (LC 684, 685); `DS.UF.3` accounts merge / equivalence classes (LC 721, 990, 1202); `DS.UF.4` grid DSU (LC 200 variant, 305 (P), 130); `DS.UF.5` Kruskal's MST (LC 1584, 1135 (P), 1489); `DS.UF.6` weighted DSU (LC 399); `DS.UF.7` DSU with rollback and offline queries (CF `dsu`); `DS.UF.8` DSU for bipartite check; `DS.UF.9` stones/regions problems (LC 947, 959, 924, 765). Tags: LC `union-find`; CF `dsu`; cp-algorithms Disjoint Set Union; Striver Step 15 DSU.

#### DS.HS: Hash-based design and caches
`DS.HS.1` LRU cache (LC 146); `DS.HS.2` LFU cache (LC 460); `DS.HS.3` randomized set with O(1) ops (LC 380, 381); `DS.HS.4` hash map/set implementation (LC 705, 706); `DS.HS.5` time-based key-value and snapshot structures (LC 981, 1146); `DS.HS.6` all-O(1) structures (LC 432); `DS.HS.7` rolling hash (see `STR.HS`); `DS.HS.8` consistent hashing and hash functions (LC tag `hash-function`).

#### DS.OR: Ordered structures
`DS.OR.1` TreeMap/TreeSet floor/ceiling (LC 220, 729, 731, 732); `DS.OR.2` order statistics (LC 315, 1649); `DS.OR.3` sliding window median (LC 480); `DS.OR.4` skip lists and balanced trees; `DS.OR.5` policy-based structures (C++ `ordered_set`). LC tag `ordered-set`.

#### DS.SD: Design problems (class and API design)
`DS.SD.1` iterators (LC 173, 284, 341); `DS.SD.2` stacks and queues with extra ops (LC 155, 232, 225, 895); `DS.SD.3` feeds and counters (LC 355, 359 (P), 362 (P), 933); `DS.SD.4` file systems and tries as design (LC 588); `DS.SD.5` circular buffers (LC 622, 641); `DS.SD.6` data stream problems (LC tag `data-stream`: median, moving average, stream of characters); `DS.SD.7` game design (tic-tac-toe, snake) as simulation; `DS.SD.8` concurrency-flavored design (see `TRK.CC`). LC tags: `design`, `iterator`, `data-stream`.

#### DS.SG: Segment tree, Fenwick tree, sparse table, sqrt decomposition
Listed under `QRY` (section D8) because they are query structures.

---

### D5. GRA: Graphs

**Tier:** 2 to 5 | **First question on any graph problem:** is the graph explicit or implicit (grid, state space, word ladder)? Weighted? Directed? Can it have cycles? What are n and m?

| ID | Pattern | Sub-patterns | Canonical | Trap |
|---|---|---|---|---|
| `GRA.RP` | Representation and traversal basics | `.1` adjacency list vs matrix vs edge list; `.2` BFS and DFS (recursive, iterative); `.3` grid as a graph (4/8 directions); `.4` implicit state-space graphs; `.5` visited-set discipline | LC 133, 200, 695 | marking visited on push vs pop |
| `GRA.BF` | BFS family | `.1` shortest path in unweighted graph; `.2` multi-source BFS (rotting oranges, walls and gates, 01 matrix); `.3` 0-1 BFS with a deque; `.4` BFS over states (word ladder, lock, sliding puzzle, bitmask states); `.5` bidirectional BFS; `.6` level-by-level BFS | LC 994, 542, 1091, 752, 127, 126, 773, 847 | state must include all that matters (for example keys held) |
| `GRA.DF` | DFS family | `.1` connected components and flood fill; `.2` cycle detection (directed with colors, undirected with parent); `.3` DFS with timestamps (tin/tout, parent, depth); `.4` Euler tour flattening; `.5` pacific/atlantic style reverse search; `.6` clone/copy graph; `.7` backtracking on graphs (all paths); `.8` recursion depth limits | LC 130, 417, 133, 207, 797 | stack overflow: convert to iterative |
| `GRA.TS` | Topological sort | `.1` Kahn's algorithm (indegrees); `.2` DFS post-order; `.3` course schedule (LC 207, 210); `.4` alien dictionary (LC 269 (P)); `.5` DP over a DAG; `.6` parallel courses and longest chain; `.7` unique ordering detection | LC 207, 210, 802, 1203, 269 (P) | cycle means no order |
| `GRA.SP` | Shortest paths | `.1` Dijkstra (heap); `.2` Dijkstra with extra state (k stops, fuel); `.3` Bellman-Ford and SPFA; `.4` Floyd-Warshall; `.5` negative cycle detection; `.6` shortest path counting; `.7` minimax / bottleneck paths (minimize the maximum edge); `.8` difference constraints; `.9` A*; `.10` Johnson; `.11` 0-1 BFS; `.12` multi-criteria paths | LC 743, 787, 1631, 778, 1334, 1976, 1514, 1129; CSES Shortest Routes I/II, Flight Discount, Cycle Finding | Dijkstra fails with negative edges |
| `GRA.MS` | Minimum spanning tree | `.1` Kruskal + DSU; `.2` Prim with heap; `.3` Boruvka; `.4` second-best MST; `.5` MST on implicit/complete graphs; `.6` max spanning tree and MST queries | LC 1584, 1135 (P), 1489; CSES Road Reparation | duplicates and ties |
| `GRA.CN` | Connectivity | `.1` bridges; `.2` articulation points; `.3` biconnected components; `.4` strongly connected components (Tarjan, Kosaraju); `.5` condensation DAG; `.6` 2-SAT; `.7` strong orientation; `.8` dynamic connectivity offline | LC 1192; CF `2-sat` | low-link correctness; parent edge in multigraphs |
| `GRA.EU` | Eulerian and Hamiltonian | `.1` Hierholzer for Euler path/circuit; `.2` Euler conditions (degrees); `.3` reconstruct itinerary; `.4` de Bruijn sequences; `.5` Hamiltonian path via bitmask DP | LC 332, 753; CSES Mail Delivery, Teleporters Path, Hamiltonian Flights | lexicographic ordering |
| `GRA.FL` | Flows and matching | `.1` max flow (Edmonds-Karp, Dinic); `.2` min cut; `.3` bipartite matching (Kuhn, Hopcroft-Karp); `.4` assignment problem (Hungarian); `.5` min-cost max-flow; `.6` flows with demands; `.7` project selection and closure; `.8` Konig's theorem and vertex covers | CSES School Dance, Distinct Routes; CF `flows`, `graph matchings` | graph modeling is the hard part |
| `GRA.BP` | Bipartite and coloring | `.1` bipartite check (BFS/DFS/DSU); `.2` possible bipartition (LC 785, 886); `.3` odd cycle logic; `.4` graph coloring heuristics | LC 785, 886 | disconnected graphs |
| `GRA.TA` | Tree algorithms on graphs | `.1` diameter and centers; `.2` LCA (binary lifting, Euler tour + RMQ, Tarjan offline); `.3` heavy-light decomposition; `.4` centroid decomposition; `.5` rerooting; `.6` small-to-large merging; `.7` tree isomorphism and hashing; `.8` Prufer codes; `.9` virtual trees; `.10` binary lifting for k-th ancestor | CSES Company Queries, Distance Queries, Tree Distances | root choice and recursion depth |
| `GRA.FG` | Functional graphs | `.1` cycle in functional graph; `.2` k-th successor by binary lifting; `.3` rho-shaped structure; CSES Planets Queries I/II, Planets Cycles | | |
| `GRA.GM` | Games on graphs | `.1` win/lose/draw by retrograde analysis; `.2` Sprague-Grundy on DAGs (see `MAT.GT`) | | |
| `GRA.SPC` | Special structures | `.1` planar graphs (cp-algorithms); `.2` grid shortest path with obstacle elimination (LC 1293); `.3` graph on permutations; `.4` cycle space and XOR basis on graphs | | |

Source tags: LC `graph` / `graph-theory`, `shortest-path`, `topological-sort`, `minimum-spanning-tree`, `strongly-connected-component`, `biconnected-component`, `eulerian-circuit`, `union-find`; CF `graphs`, `dfs and similar`, `shortest paths`, `dsu`, `flows`, `graph matchings`, `2-sat`, `trees`; CSES Graph Algorithms (36 problems, `VERIFY`), Tree Algorithms; NeetCode Graphs and Advanced Graphs; Striver Step 15 (Learning, BFS/DFS problems, Topo sort, Shortest path, DSU, MST, others); cp-algorithms Graphs section (traversal, connected components/bridges, shortest paths, spanning trees, cycles, LCA, flows, matchings, miscellaneous).

---

### D6. MAT: Math, number theory, combinatorics, geometry, bits and games

| ID | Pattern | Sub-patterns | Canonical / source | Trap |
|---|---|---|---|---|
| `MAT.NT` | Number theory | `.1` gcd/lcm and Euclid (extended Euclid, Diophantine); `.2` primes and sieves (Eratosthenes, linear, segmented); `.3` primality tests and factorization (trial division, Miller-Rabin, Pollard rho); `.4` modular arithmetic (inverse, exponentiation, CRT, discrete log, primitive roots); `.5` divisors and multiplicative functions (phi, Mobius, divisor sums); `.6` base conversion and digit sums; `.7` Fibonacci and fast doubling | LC 204, 50, 1979; CSES Exponentiation, Counting Divisors, Common Divisors, Sum of Divisors; cp-algorithms Algebra | overflow before mod; negative modulo |
| `MAT.CB` | Combinatorics | `.1` binomial coefficients mod p (factorials, Lucas); `.2` Catalan numbers and bracket sequences; `.3` stars and bars; `.4` inclusion-exclusion; `.5` Burnside / Polya; `.6` derangements and Stirling numbers; `.7` generating combinations/permutations; `.8` pigeonhole; `.9` counting with symmetry | CSES Binomial Coefficients; LC 62, 96, 1735 | precompute inverse factorials |
| `MAT.PR` | Probability and sampling | `.1` expectation and linearity of expectation; `.2` reservoir sampling; `.3` rejection sampling; `.4` shuffle correctness (Fisher-Yates); `.5` weighted random pick | LC 384, 398, 528, 470; LC tags `probability-and-statistics`, `reservoir-sampling`, `rejection-sampling` | bias in naive shuffle |
| `MAT.GE` | Geometry | `.1` vectors, cross/dot products, orientation; `.2` segment intersection; `.3` polygon area and point in polygon; `.4` convex hull (Andrew, Graham); `.5` rotating calipers; `.6` closest pair; `.7` sweep line geometry; `.8` Pick's theorem and lattice points; `.9` circles and tangents; `.10` half-plane intersection; `.11` Manhattan distance transforms; `.12` minimum enclosing circle; `.13` Delaunay/Voronoi | LC 149, 223, 1232, 836, 587; CSES Geometry section; cp-algorithms Geometry | floating point; use integer cross products |
| `MAT.NM` | Numerical methods and linear algebra | `.1` Gaussian elimination and determinants; `.2` matrix exponentiation; `.3` linear recurrences; `.4` FFT / NTT and polynomial operations; `.5` Newton's method; `.6` Simpson integration; `.7` big integer arithmetic | LC 43, 67, 415; CF `fft`, `matrices` | modulus must support NTT |
| `MAT.BT` | Bit manipulation | `.1` basic ops (set/clear/toggle/check, lowbit); `.2` XOR properties (single number, swap, parity); `.3` counting bits and popcount DP; `.4` submask and subset enumeration; `.5` bitwise AND/OR range tricks; `.6` Gray code; `.7` bitset optimization; `.8` XOR basis (linear basis); `.9` bitwise tries; `.10` bitmask as set state (see `DP.BM`) | LC 136, 191, 338, 190, 231, 201, 260, 137, 421, 461; Striver Step 8; cp-algorithms Bit manipulation | sign bits and shifts of negative numbers |
| `MAT.GT` | Game theory | `.1` Nim and Nim variants; `.2` Sprague-Grundy numbers; `.3` minimax and alpha-beta; `.4` parity and symmetry strategies; `.5` misere games; `.6` games on graphs; `.7` DP games (see `DP.GM`) | LC 292, 486, 877, 1140; CF `games`; cp-algorithms Sprague-Grundy theorem, Games on arbitrary graphs | misere differs from normal play |
| `MAT.SC` | Scheduling theory | `.1` one machine ordering; `.2` two machines (Johnson's rule); `.3` deadlines and durations | cp-algorithms Schedules; CF `schedules` | |
| `MAT.EX` | Expression parsing | `.1` shunting-yard; `.2` recursive descent; `.3` calculators | LC 224, 227, 772 (P); CF `expression parsing`; cp-algorithms Expression parsing | unary minus |
| `MAT.IN` | Math tricks in interviews | digit manipulation, palindromic numbers, happy numbers, roman numerals, excel columns, trailing zeros of factorial, reverse integer with overflow | LC 7, 9, 12, 13, 168, 171, 172, 202, 258, 66 | overflow checks |
| `MAT.CN` | Constructive and parity reasoning | invariants, coloring arguments, parity, pigeonhole, extremal principle | CF `constructive algorithms`, `math` | |

Source tags: LC `math`, `number-theory`, `combinatorics`, `geometry`, `bit-manipulation`, `bitmask`, `game-theory`, `probability-and-statistics`; CF `math`, `number theory`, `combinatorics`, `geometry`, `bitmasks`, `probabilities`, `matrices`, `chinese remainder theorem`, `fft`; CSES Mathematics (Exponentiation, Counting Divisors, Common Divisors, Sum of Divisors, Binomial Coefficients, and more, `VERIFY`), Geometry; NeetCode Math and Geometry and Bit Manipulation; cp-algorithms Algebra, Combinatorics, Numerical Methods, Linear Algebra, Geometry.

---

### D7. STR: Strings

| ID | Pattern | Sub-patterns | Canonical / source | Trap |
|---|---|---|---|---|
| `STR.BS` | String basics and parsing | `.1` reverse/split/join and tokenization (LC 151, 557); `.2` atoi / number parsing (LC 8); `.3` compression and run-length (LC 443, 38); `.4` zigzag and formatting (LC 6, 68); `.5` case and character classes; `.6` big-number string arithmetic (LC 43, 67, 415) | | whitespace, sign, overflow |
| `STR.PL` | Palindromes | `.1` expand around center (LC 5, 647); `.2` DP table (LC 516, 132); `.3` Manacher's algorithm (cp-algorithms); `.4` palindromic tree; `.5` palindrome pairs with trie/hash (LC 336); `.6` shortest palindrome via KMP (LC 214) | | odd vs even centers |
| `STR.AN` | Anagram and permutation matching | `.1` frequency compare window (LC 242, 438, 567); `.2` group by signature (LC 49); `.3` substring with concatenation (LC 30) | | |
| `STR.MT` | Pattern matching | `.1` KMP / prefix function (LC 28, 459, 1392); `.2` Z-function (LC 2223); `.3` Rabin-Karp; `.4` Boyer-Moore; `.5` Aho-Corasick for many patterns; `.6` regex/wildcard via DP (see `DP.SQ`) | cp-algorithms String Processing; CSES String Algorithms (String Matching, Finding Borders, Finding Periods, Minimal Rotation, Longest Palindrome, Required Substring, Palindrome Queries, Word Combinations, Distinct Substrings, Repeating Substring, `VERIFY`) | border vs period |
| `STR.HS` | String hashing | `.1` polynomial rolling hash; `.2` double hashing / anti-collision; `.3` LCP via hash + binary search (LC 1044); `.4` duplicate substrings (LC 187); `.5` hashing structures (tree hashing) | LC tag `rolling-hash`; CF `hashing`; cp-algorithms String Hashing | anti-hash tests; use random base |
| `STR.SF` | Suffix structures | `.1` suffix array and LCP array; `.2` suffix automaton; `.3` suffix tree (Ukkonen); `.4` distinct substring counting; `.5` longest repeated substring; `.6` Lyndon factorization and minimal rotation | LC tag `suffix-array`; CF `string suffix structures`; cp-algorithms Suffix Array, Suffix Automaton, Suffix Tree, Lyndon | memory and complexity |
| `STR.SQ` | Subsequence problems | `.1` is-subsequence (LC 392); `.2` count distinct subsequences (LC 115, 940); `.3` LCS and edit distance (see `DP.SQ`); `.4` smallest subsequence of distinct characters (LC 1081) | | |
| `STR.GR` | String greedy and lexicographic | `.1` remove k digits / duplicates (LC 402, 316); `.2` partition labels (LC 763); `.3` reorganize string (LC 767); `.4` custom order sorting (LC 179, 791) | | |
| `STR.SW` | String windows | see `ARR.SW` (LC 3, 76, 424, 438, 567, 1456) | | |
| `STR.TR` | String + trie | see `DS.TRIE` | | |
| `STR.RP` | Repetitions and periodicity | `.1` repeated substring (LC 459); `.2` periods and borders; `.3` finding repetitions (Main-Lorentz, cp-algorithms); `.4` string rotation checks | CSES Finding Periods | |

Source tags: LC `string`, `string-matching`, `rolling-hash`, `suffix-array`; CF `strings`, `hashing`, `string suffix structures`; Striver Step 5 (basic, medium) and Step 18 (hard strings); CSES String Algorithms; cp-algorithms String Processing.

---

### D8. QRY: Query, offline and advanced structure techniques

| ID | Pattern | Sub-patterns | Canonical / source |
|---|---|---|---|
| `QRY.RQ` | Range queries on static arrays | `.1` prefix sums (see `ARR.PS`); `.2` sparse table for RMQ (idempotent queries); `.3` min/max stack and queue; `.4` sqrt tree | CSES Static Range Sum Queries, Static Range Minimum Queries; cp-algorithms Sparse Table |
| `QRY.SG` | Segment trees | `.1` point update, range query; `.2` lazy propagation (range update); `.3` iterative/bottom-up segment tree; `.4` merge-sort tree; `.5` persistent segment tree; `.6` segment tree beats; `.7` segment tree on coordinates (compression); `.8` descent (find first index with property) | LC 307, 699, 850, 2407; CSES Dynamic Range Sum/Minimum Queries, Range Update Queries, Hotel Queries, Salary Queries, Subarray Sum Queries, Range Updates and Sums, Polynomial Queries; cp-algorithms Segment Tree |
| `QRY.BT` | Fenwick / BIT | `.1` point update prefix query; `.2` range update point query; `.3` inversion counting (LC 315, 493); `.4` 2D BIT; `.5` BIT binary descent for k-th | LC 307, 315, 1649; cp-algorithms Fenwick Tree |
| `QRY.SQ` | Sqrt decomposition and Mo's algorithm | `.1` block decomposition; `.2` Mo's offline queries; `.3` Mo on trees; `.4` sqrt on queries | cp-algorithms Sqrt Decomposition |
| `QRY.CC` | Coordinate compression | compress values to ranks before BIT/segment tree | CSES Distinct Values Queries |
| `QRY.OF` | Offline processing | `.1` sort queries and sweep (LC 1851, 1847); `.2` offline DSU; `.3` CDQ divide and conquer; `.4` parallel binary search | |
| `QRY.CD` | CDQ and D&C on time | offline dynamic problems | CF `divide and conquer` |
| `QRY.PB` | Parallel binary search | answer many monotone queries together | |
| `QRY.BL` | Binary lifting | `.1` k-th ancestor; `.2` LCA; `.3` jump pointers on functional graphs | CSES Planets Queries |
| `QRY.LS` | Line sweep | `.1` events sorted by coordinate; `.2` sweep + ordered set; `.3` sweep + segment tree (rectangle union) | LC 218, 850; LC tag `line-sweep` |
| `QRY.SM` | Small-to-large merging and DSU on tree | | CF `data structures`, `trees` |
| `QRY.HD` | Heavy structures | HLD, centroid decomposition, link-cut trees, treaps/splay (implicit keys), persistent structures, wavelet trees, KD-trees | cp-algorithms HLD, Centroid decomposition, Treap |
| `QRY.RM` | Range median / k-th / distinct counts | merge-sort tree, persistent segment tree, wavelet tree | CSES Distinct Values Queries |
| `QRY.TA` | Techniques for amortization | amortized analysis, potential functions, two pointers as amortization | FND.CX |

Tags: LC `segment-tree`, `binary-indexed-tree`, `line-sweep`, `ordered-set`, `merge-sort`; CF `data structures`; Striver (advanced, not in A2Z core); cp-algorithms Data Structures.

---

### D9. TRK: Optional tracks (off by default)

These exist so the coverage audit can map every LeetCode category, but they are **not** part of the daily card unless the user turns a track on.

| ID | Track | Contents |
|---|---|---|
| `TRK.SQ` | SQL / Database | joins, group by and having, window functions (rank, lag/lead, running totals), self-joins, anti-joins, recursive CTEs, pivoting, deduplication, gaps and islands |
| `TRK.CC` | Concurrency | ordering with semaphores/locks/condition variables, producer-consumer, bounded blocking queue, dining philosophers, thread-safe counters (LeetCode category `concurrency`) |
| `TRK.SH` | Shell | grep/sed/awk one-liners, parsing files (LeetCode category `shell`) |
| `TRK.JS` | JavaScript | closures, promises, async patterns, array methods (LeetCode category `javascript`) |
| `TRK.PD` | Pandas | dataframe filtering, grouping, merging (LeetCode category `pandas`) |
| `TRK.IN` | Interactive problems | binary search with queries, guess games, adaptive judges (LC tag `interactive`; CF `interactive`, `communication`) |

---

## 10. Recognition layer

This layer is what turns a problem catalogue into **pattern recognition training**. It is stored as data and powers the recognition drill (section 6.2), the confusion matrix (section 17) and search.

### 10.1 The recognition routine (show on every pattern page)

1. Write the brute force in one sentence (choices, validity check, what is minimized).
2. Rewrite the validity check **per element**: what does each element independently demand?
3. Note the **shape** of the data (sorted? contiguous? tree? graph? intervals? strings?) and the **constraints** (section 10.2).
4. Match the shape to a pattern family (section 10.3).
5. Look for a **forced or dominated move** (greedy) or an **overlapping subproblem** (DP).
6. Test the pattern on a tiny counterexample before coding.

### 10.2 Constraint to complexity table

| Input size | Typical target | Likely techniques |
|---|---|---|
| n <= 10 | O(n!) or O(2^n * n) | permutations, brute force, backtracking |
| n <= 20 to 25 | O(2^n) to O(2^n * n) | bitmask DP, subset enumeration, meet-in-the-middle for 40 |
| n <= 40 | O(2^(n/2)) | meet in the middle |
| n <= 100 | O(n^3) or O(n^4) with small constant | Floyd-Warshall, interval DP, cubic DP |
| n <= 500 | O(n^3) | Floyd-Warshall, interval DP |
| n <= 5,000 | O(n^2) | quadratic DP, LCS/edit distance, pairwise checks |
| n <= 10^5 | O(n log n) or O(n sqrt n) | sorting, heap, binary search, segment tree, two pointers, DSU, Dijkstra |
| n <= 10^6 | O(n) or O(n log n) | linear scans, sieve, prefix sums, BFS |
| n <= 10^7 | O(n) | linear sieve, simple loops |
| n up to 10^9 or 10^18 | O(log n) or O(sqrt n) | binary search on answer, math, fast exponentiation, digit DP |
| value limit 1e9+7 / 998244353 | counting | modular arithmetic, combinatorics, counting DP |
| "queries" q up to 10^5 with n up to 10^5 | O((n+q) log n) | prefix sums, segment tree/BIT, sparse table, offline processing |
| grid up to 1000 x 1000 | O(nm) | BFS/DFS, DP on grid, 2D prefix sums |
| strings up to 10^5 or 10^6 | O(n) or O(n log n) | KMP, Z, hashing, suffix array, sliding window |

Rule of thumb: about 10^8 simple operations per second in C++, about 10^7 in Python and JavaScript for tight loops.

### 10.3 Signal dictionary (phrase or shape to candidate patterns)

| In the statement | Candidate patterns |
|---|---|
| "contiguous subarray/substring", "longest", "shortest", "at most K" | `ARR.SW`, `ARR.PS.2`, `ARR.KD` |
| "subarray sum equals K" with negatives | `ARR.PS.2` (not a window) |
| "sorted array", "pair/triplet with sum" | `ARR.TP`, `SRC.BS` |
| "minimum possible maximum", "maximum possible minimum", "smallest x such that feasible" | `SRC.BS.6` to `SRC.BS.8` |
| "k-th smallest/largest", "top K", "stream median" | `DS.HP`, `ARR.SO.5` (quickselect), `SRC.BS.8` |
| "intervals", "meetings", "overlap", "merge" | `SRC.IV`, `SRC.GR.1`, `SRC.GR.2` |
| "minimum number of ... to cover/hit all" | `SRC.GR.2`, `SRC.GR.3`, `SRC.IV.7` |
| "number of ways" | `DP.CN`, `DP.KN`, `MAT.CB` |
| "minimum cost", "maximum profit" with choices over a sequence | `DP`, then test greedy |
| "all possible", "generate all", small n | `SRC.BT`, `SRC.BF.2` |
| "next greater/smaller", "span", "histogram" | `ARR.MS` |
| "valid parentheses", "nested", "evaluate expression" | `ARR.ST` |
| "cycle in linked list", "middle node" | `ARR.FS` |
| "shortest path" unweighted | `GRA.BF` |
| "shortest path" weighted, non-negative | `GRA.SP.1` |
| "shortest path" with negative edges | `GRA.SP.3` |
| "all pairs shortest" with n <= 400 | `GRA.SP.4` |
| "order", "prerequisites", "dependencies" | `GRA.TS` |
| "connected", "groups", "merge accounts" | `DS.UF`, `GRA.DF` |
| "minimum cost to connect all" | `GRA.MS` |
| "bipartite", "two groups" | `GRA.BP` |
| "bridge", "critical connection" | `GRA.CN` |
| "words with common prefix", "autocomplete" | `DS.TRIE` |
| "range sum query with updates" | `QRY.SG`, `QRY.BT` |
| "count inversions / smaller after self" | `QRY.BT`, `SRC.DC.1` |
| "palindrome" | `STR.PL`, `DP.IN.3`, `ARR.TP.7` |
| "pattern in text", "borders", "period" | `STR.MT` |
| "XOR", "single number", "bitwise" | `MAT.BT` |
| "n <= 20", "visit all", "assign to people" | `DP.BM` |
| "game", "optimal play", "winner" | `DP.GM`, `MAT.GT` |
| "modulo 1e9+7" | counting (`DP.CN`, `MAT.CB`) |
| "circular array" | `ARR.SW.8`, `DP.CT`, double the array or index modulo |
| "in place, O(1) space, values 1..n" | `ARR.CS` |
| "design a data structure" | `DS.SD`, `DS.HS` |
| "grid", "islands", "flood", "rotting" | `GRA.DF`, `GRA.BF` |
| "tree path / ancestor / subtree" | `DS.TR`, `DP.TR`, `GRA.TA` |
| "random", "sample", "shuffle" | `MAT.PR` |

### 10.4 Confusable pairs (discriminators)

These feed the recognition drill: a decoy from the confusable partner is shown next to the true answer.

| Pair | How to tell them apart |
|---|---|
| Sliding window vs prefix sum + hashmap | Window needs monotone validity (usually non-negative values). Negatives or "exactly K sum" with negatives means prefix + hash. |
| Sliding window vs two pointers (opposite ends) | Window: contiguous segment moves. Opposite ends: pointers move inward over a sorted array. |
| Greedy vs DP | Greedy has a provable never-worse choice; if a tiny counterexample exists (coin change), use DP. |
| DP vs backtracking | If subproblems repeat and a small state captures them, DP. If you must output all solutions, backtracking. |
| BFS vs Dijkstra | Unweighted or equal weights: BFS. Non-negative varying weights: Dijkstra. Weights 0/1: 0-1 BFS. |
| Dijkstra vs Bellman-Ford | Negative edges or negative cycles: Bellman-Ford. |
| DFS vs BFS | Shortest in edges needs BFS. Existence, components, cycles, topological order: DFS. |
| Union-Find vs DFS | Offline/incremental connectivity: DSU. One-time traversal or path info: DFS. |
| Binary search on array vs on answer | Array: search the data. Answer: predicate `feasible(x)` is monotone. |
| Heap vs sorting | One-time ordering: sort. Repeated insert/extract or streaming: heap. |
| Stack vs monotonic stack | Plain stack: matching/undo. Monotonic: next greater/smaller, spans. |
| Segment tree vs BIT vs sparse table | Static + idempotent: sparse table. Prefix-decomposable updates: BIT. General ranges/lazy: segment tree. |
| Trie vs hash set of prefixes | Many prefix queries and ordered traversal: trie. Exact membership: hash set. |
| Kadane vs prefix-min | Max subarray sum: Kadane. Subarray sum constraint with bounds: prefix + ordered set/deque. |
| Interval greedy: sort by start vs end | Earliest **end** for scheduling and stabbing; earliest **start** for merging. |
| Counting DP vs combinatorics formula | Constraints on order and adjacency: DP. Pure selection: binomial formulas. |
| Topological sort vs DFS cycle detection | Need an order: topo. Only need yes/no: either. |
| Two heaps vs sorted structure | Median of stream: two heaps. Need arbitrary deletes: ordered set or lazy deletion. |

### 10.5 Recognition drill generator (spec)

Given a target sub-pattern `S`:
1. Pick 1 problem from the user's bank whose primary sub-pattern is `S`.
2. Pick 2 decoys from sub-patterns listed as confusable with `S` (section 10.4), preferring problems the user has solved.
3. Show only statements (no tags, no code). Ask "which one belongs to S?" and "which pattern do the others belong to?".
4. Store the guess, correctness, and response time as events.
5. If the bank has fewer than 3 usable problems, fall back to seed canonical problems' titles plus the user's pasted statement for those solved; if none exist, skip the drill and say why.

---

## 11. Coverage contract and mapping tables

### 11.1 Definition of "100% coverage"

Coverage is achieved when **all** of these hold, checked by a script run in CI and weekly:

1. Every tag in the **committed LeetCode reference list** maps to at least one catalogue node (table 11.2).
2. Every **Codeforces tag** (fetched live from `problemset.problems`) maps to at least one node (table 11.3).
3. Every **CSES section** maps (table 11.4).
4. Every **cp-algorithms navigation section and article** maps to a node (table 11.5, article level by script).
5. Every **NeetCode category** and every **Striver A2Z step and lecture** maps (tables 11.6, 11.7).
6. Every pattern named in the **Grokking-style lists** (Design Gurus 20 patterns, AlgoMaster 15 patterns, Sean Prashad's list) maps (table 11.8).
7. Every node has the required fields (section 8.2) and at least 3 canonical problems, or a documented reason why not.
8. The **Unmapped inbox** is empty or each item has an owner and a status.

The audit output is a report: counts per source, unmapped items, nodes lacking problems, nodes lacking traps, orphaned canonical problems.

### 11.2 LeetCode topic tags to catalogue nodes

This is the owner-supplied static reference list. The versioned list in `data/taxonomy/leetcode_reference_tags.json` normalizes aliases and category names into separate entries.

| LeetCode tag | Primary node(s) |
|---|---|
| array | `ARR.AH`, `ARR.TP`, `ARR.PS` |
| string | `STR.*` |
| hash-table | `ARR.AH`, `DS.HS` |
| dynamic-programming | `DP.*` |
| math | `MAT.NT`, `MAT.IN`, `MAT.CN` |
| sorting | `ARR.SO` |
| greedy | `SRC.GR` |
| depth-first-search | `GRA.DF`, `DS.TR.1` |
| binary-search | `SRC.BS` |
| database | `TRK.SQ` |
| matrix | `ARR.MX` |
| tree | `DS.TR` |
| breadth-first-search | `GRA.BF`, `DS.TR.2` |
| bit-manipulation | `MAT.BT` |
| two-pointers | `ARR.TP`, `ARR.FS` |
| binary-tree | `DS.TR` |
| heap-priority-queue | `DS.HP` |
| stack | `ARR.ST`, `ARR.MS` |
| prefix-sum | `ARR.PS` |
| graph / graph-theory | `GRA.*` |
| simulation | `FND.SIM` |
| counting | `ARR.AH.1`, `ARR.SO.3` |
| sliding-window | `ARR.SW` |
| design | `DS.SD`, `DS.HS` |
| backtracking | `SRC.BT` |
| enumeration | `SRC.BF.3` |
| linked-list | `DS.LL`, `ARR.FS` |
| union-find | `DS.UF` |
| ordered-set | `DS.OR` |
| monotonic-stack | `ARR.MS` |
| number-theory | `MAT.NT` |
| trie | `DS.TRIE` |
| segment-tree | `QRY.SG` |
| recursion | `SRC.BT`, `SRC.DC`, `DP.TD` |
| divide-and-conquer | `SRC.DC` |
| queue | `ARR.QD` |
| combinatorics | `MAT.CB` |
| binary-search-tree | `DS.BST` |
| bitmask | `DP.BM`, `SRC.BF.2` |
| memoization | `DP.TD` |
| geometry | `MAT.GE` |
| binary-indexed-tree | `QRY.BT` |
| hash-function | `DS.HS.8`, `STR.HS` |
| topological-sort | `GRA.TS` |
| string-matching | `STR.MT` |
| shortest-path | `GRA.SP` |
| rolling-hash | `STR.HS` |
| game-theory | `MAT.GT`, `DP.GM` |
| data-stream | `DS.SD.6` |
| interactive | `TRK.IN` |
| monotonic-queue | `ARR.MS.6`, `ARR.SW.6` |
| brainteaser | `SRC.BF.8` |
| doubly-linked-list | `DS.LL.10` |
| merge-sort | `SRC.DC.1`, `ARR.SO.4` |
| randomized | `SRC.BF.4`, `MAT.PR` |
| quickselect | `ARR.SO.5` |
| counting-sort | `ARR.SO.3` |
| iterator | `DS.SD.1` |
| probability-and-statistics | `MAT.PR`, `DP.PB` |
| concurrency | `TRK.CC` |
| bucket-sort | `ARR.SO.3` |
| suffix-array | `STR.SF` |
| line-sweep | `QRY.LS`, `SRC.IV.5` |
| minimum-spanning-tree | `GRA.MS` |
| shell | `TRK.SH` |
| reservoir-sampling | `MAT.PR.2` |
| strongly-connected-component | `GRA.CN.4` |
| eulerian-circuit | `GRA.EU` |
| radix-sort | `ARR.SO.3` |
| rejection-sampling | `MAT.PR.3` |
| biconnected-component | `GRA.CN.3` |
| (LeetCode categories) javascript, pandas | `TRK.JS`, `TRK.PD` |

### 11.3 Codeforces tags to catalogue nodes

List confirmed from the Codeforces problemset filter during research (`VERIFY` live; the API returns tag strings in `problem.tags`).

| Codeforces tag | Node(s) |
|---|---|
| 2-sat | `GRA.CN.6` |
| binary search | `SRC.BS` |
| bitmasks | `MAT.BT`, `DP.BM` |
| brute force | `FND.BF`, `SRC.BF` |
| chinese remainder theorem | `MAT.NT.4` |
| combinatorics | `MAT.CB` |
| communication | `TRK.IN` |
| constructive algorithms | `SRC.BF.7`, `MAT.CN` |
| data structures | `DS.*`, `QRY.*` |
| dfs and similar | `GRA.DF` |
| divide and conquer | `SRC.DC`, `QRY.CD` |
| dp | `DP.*` |
| dsu | `DS.UF` |
| expression parsing | `MAT.EX` |
| fft | `MAT.NM.4`, `SRC.DC.7` |
| flows | `GRA.FL` |
| games | `MAT.GT`, `DP.GM` |
| geometry | `MAT.GE` |
| graph matchings | `GRA.FL.3` |
| graphs | `GRA.*` |
| greedy | `SRC.GR` |
| hashing | `STR.HS`, `DS.HS` |
| implementation | `FND.SIM` |
| interactive | `TRK.IN` |
| math | `MAT.*` |
| matrices | `MAT.NM` |
| meet-in-the-middle | `SRC.BF.1` |
| number theory | `MAT.NT` |
| probabilities | `MAT.PR`, `DP.PB` |
| schedules | `MAT.SC`, `SRC.GR.10` |
| shortest paths | `GRA.SP` |
| sortings | `ARR.SO` |
| string suffix structures | `STR.SF` |
| strings | `STR.*` |
| ternary search | `SRC.TS` |
| trees | `DS.TR`, `GRA.TA`, `DP.TR` |
| two pointers | `ARR.TP`, `ARR.SW` |

Codeforces also assigns a numeric **rating** per problem (800 to 3500), which the app maps to tiers: <= 1200 tier 1-2, 1300-1700 tier 2-3, 1800-2200 tier 3-4, 2300+ tier 4-5.

### 11.4 CSES sections to catalogue nodes

Sections observed during research (counts vary by site version; `VERIFY`): Introductory Problems; Sorting and Searching; Dynamic Programming; Graph Algorithms; Range Queries; Tree Algorithms; Mathematics; String Algorithms; Geometry; Advanced Techniques; Sliding Window Problems; Additional Problems.

| CSES section | Node(s) |
|---|---|
| Introductory Problems | `FND.SIM`, `SRC.BF`, `MAT.CN`, `MAT.BT`, `SRC.BT` |
| Sorting and Searching | `ARR.SO`, `SRC.BS`, `SRC.GR`, `ARR.TP`, `DS.HP`, `ARR.PS` |
| Dynamic Programming | `DP.*` |
| Graph Algorithms | `GRA.*` |
| Range Queries | `QRY.RQ`, `QRY.SG`, `QRY.BT`, `ARR.PS` |
| Tree Algorithms | `DS.TR`, `GRA.TA`, `DP.TR`, `QRY.BL` |
| Mathematics | `MAT.NT`, `MAT.CB`, `MAT.NM`, `MAT.GT` |
| String Algorithms | `STR.*` |
| Geometry | `MAT.GE` |
| Advanced Techniques | `QRY.*`, `SRC.BF.1`, `DP.OP`, `ARR.SW` |
| Sliding Window Problems | `ARR.SW`, `ARR.MS.6`, `DS.HP.3` |
| Interactive Problems | `TRK.IN` |
| Bitwise Operations | `MAT.BT` |
| Construction Problems | `SRC.BF.7`, `MAT.CN` |
| Advanced Graph Problems | `GRA.*` |
| Counting Problems | `MAT.CB`, `DP.CN` |
| Additional Problems I | mixed: classify each imported problem |
| Additional Problems II | mixed: classify each imported problem |

### 11.5 cp-algorithms navigation to catalogue nodes

Sections verified from the live navigation page on 2026-12-16 (page last updated 2026-06-10).

| cp-algorithms section | Node(s) |
|---|---|
| Algebra: Fundamentals (binary exponentiation, Euclid, extended Euclid, Diophantine, Fibonacci) | `MAT.NT.1`, `MAT.NT.4`, `MAT.NT.7` |
| Algebra: Prime numbers (sieves, primality tests, factorization) | `MAT.NT.2`, `MAT.NT.3` |
| Algebra: Number-theoretic functions, Modular arithmetic, Number systems | `MAT.NT.4`, `MAT.NT.5`, `MAT.NT.6`, `MAT.BT.6` |
| Algebra: Miscellaneous (bit manipulation, submasks, big integers, FFT, polynomials, continued fractions) | `MAT.BT`, `MAT.NM` |
| Data Structures: Fundamentals (min stack/queue, sparse table) | `ARR.ST.6`, `QRY.RQ.2` |
| Data Structures: Trees (DSU, Fenwick, sqrt decomposition, segment tree, treap, sqrt tree, randomized heap) | `DS.UF`, `QRY.BT`, `QRY.SQ`, `QRY.SG`, `DS.BST.8`, `QRY.RQ.4` |
| Data Structures: Advanced (deleting in O(T(n) log n)) | `QRY.HD` |
| Dynamic Programming (intro, knapsack, LIS, D&C DP, Knuth, broken profile, largest zero submatrix) | `DP.*`, `DP.OP`, `DP.BM.5` |
| String Processing (hashing, Rabin-Karp, prefix function, Z, suffix array, Aho-Corasick, suffix tree, suffix automaton, Lyndon, expression parsing, Manacher, repetitions) | `STR.*`, `MAT.EX` |
| Linear Algebra (Gauss, determinants, rank) | `MAT.NM.1` |
| Combinatorics (binomials, Catalan, inclusion-exclusion, Burnside, stars and bars, generating combinations, bishops, bracket sequences, labeled graphs) | `MAT.CB` |
| Numerical Methods (binary search, ternary search, Newton, simulated annealing, Simpson) | `SRC.BS.9`, `SRC.TS`, `MAT.NM`, `SRC.BF.5` |
| Geometry (elementary operations, polygons, convex hull, sweep line, planar graphs, miscellaneous) | `MAT.GE`, `QRY.LS` |
| Graphs (traversal, components/bridges/SCC, shortest paths, MST, cycles, LCA, flows, matchings, topological sort, connectivity, 2-SAT, HLD, centroid) | `GRA.*` |
| Miscellaneous: Sequences (RMQ, max-sum segment, k-th order statistic, MEX) | `QRY.RQ`, `ARR.KD`, `ARR.SO.5` |
| Miscellaneous: Game theory (games on graphs, Sprague-Grundy) | `MAT.GT`, `GRA.GM` |
| Miscellaneous: Schedules | `MAT.SC`, `SRC.GR.10` |
| Miscellaneous: Tortoise and hare, Josephus, 15 puzzle, Stern-Brocot | `ARR.FS`, `ARR.QD.3`, `SRC.BF.6`, `MAT.NT` |

Licensing note: cp-algorithms text is CC BY-SA 4.0. Link and attribute; do not copy articles into the app unless share-alike obligations are met.

### 11.6 NeetCode categories to catalogue nodes

The 18 categories observed on the NeetCode 150 roadmap (`VERIFY` ordering and counts on neetcode.io): Arrays and Hashing; Two Pointers; Sliding Window; Stack; Binary Search; Linked List; Trees; Tries; Heap / Priority Queue; Backtracking; Graphs; Advanced Graphs; 1-D DP; 2-D DP; Greedy; Intervals; Math and Geometry; Bit Manipulation. (One source reports about 28 easy, 97 medium and 25 hard problems; treat as approximate.)

| NeetCode category | Node(s) |
|---|---|
| Arrays and Hashing | `ARR.AH`, `ARR.PS`, `ARR.SO` |
| Two Pointers | `ARR.TP` |
| Sliding Window | `ARR.SW` |
| Stack | `ARR.ST`, `ARR.MS` |
| Binary Search | `SRC.BS` |
| Linked List | `DS.LL`, `ARR.FS` |
| Trees | `DS.TR`, `DS.BST` |
| Tries | `DS.TRIE` |
| Heap / Priority Queue | `DS.HP` |
| Backtracking | `SRC.BT` |
| Graphs | `GRA.RP`, `GRA.BF`, `GRA.DF`, `GRA.TS`, `DS.UF` |
| Advanced Graphs | `GRA.SP`, `GRA.MS`, `GRA.EU` |
| 1-D DP | `DP.LN`, `DP.KN`, `DP.LS` |
| 2-D DP | `DP.GD`, `DP.SQ`, `DP.IN`, `DP.ST` |
| Greedy | `SRC.GR` |
| Intervals | `SRC.IV` |
| Math and Geometry | `MAT.NT`, `MAT.GE`, `MAT.IN`, `ARR.MX` |
| Bit Manipulation | `MAT.BT` |

### 11.7 Striver A2Z steps to catalogue nodes

Steps 1 to 9 were visible in public repositories mirroring the sheet; steps 10 to 18 are from memory. **Codex must re-verify the full structure against the live takeuforward.org sheet** because it has been revised over time and the sheet is a user-maintained import (no public API was found).

| Step | Topic (as understood) | Node(s) |
|---|---|---|
| 1 | Learn the basics (language basics, patterns, STL, basic math, basic recursion, basic hashing) | `FND.*`, `ARR.AH` |
| 2 | Learn important sorting techniques | `ARR.SO.7` |
| 3 | Arrays (easy, medium, hard) | `ARR.*` |
| 4 | Binary Search (1D, on answers, 2D) | `SRC.BS` |
| 5 | Strings (basic/easy, medium) | `STR.BS`, `STR.AN`, `STR.PL` |
| 6 | Linked List (single, double, medium, hard) | `DS.LL` |
| 7 | Recursion (subsequence patterns, trying all combos) | `SRC.BT` |
| 8 | Bit Manipulation (concepts, interview problems, advanced maths) | `MAT.BT`, `MAT.NT` |
| 9 | Stack and Queues (learning, prefix/infix/postfix, monotonic, implementation, hard) | `ARR.ST`, `ARR.MS`, `ARR.QD` |
| 10 | Sliding Window and Two Pointer combined | `ARR.SW`, `ARR.TP` |
| 11 | Heaps | `DS.HP` |
| 12 | Greedy Algorithms | `SRC.GR`, `SRC.IV` |
| 13 | Binary Trees | `DS.TR` |
| 14 | Binary Search Trees | `DS.BST` |
| 15 | Graphs | `GRA.*`, `DS.UF` |
| 16 | Dynamic Programming | `DP.*` |
| 17 | Tries | `DS.TRIE` |
| 18 | Strings (advanced) | `STR.MT`, `STR.HS`, `STR.SF` |

### 11.8 Interview-pattern lists to catalogue nodes

Lists observed during research: Design Gurus "20 LeetCode patterns" (including Two Pointers, Sliding Window, Modified Binary Search, Tree DFS, Tree BFS, Island/Matrix Traversal, 0/1 Knapsack, Backtracking, Subsets, Bitwise XOR, Fast and Slow Pointers, Merge Intervals, Monotonic Stack, Topological Sort, In-place Reversal of a Linked List, Two Heaps, Cyclic Sort, K-way Merge, Multi-threaded; `VERIFY` the full 20), AlgoMaster "15 LeetCode patterns", Sean Prashad's LeetCode Patterns (about 179 questions grouped by pattern), and the older "14 Patterns" (Grokking) including Top K Elements.

| Pattern name in those lists | Node(s) |
|---|---|
| Two Pointers | `ARR.TP` |
| Sliding Window | `ARR.SW` |
| Fast and Slow Pointers | `ARR.FS` |
| Merge Intervals | `SRC.IV` |
| Cyclic Sort | `ARR.CS` |
| In-place Reversal of a Linked List | `DS.LL.1` |
| Tree BFS | `DS.TR.2`, `GRA.BF` |
| Tree DFS | `DS.TR`, `GRA.DF` |
| Island (Matrix Traversal) | `GRA.DF.1`, `ARR.MX.5` |
| Two Heaps | `DS.HP.3` |
| Subsets | `SRC.BT.1` |
| Modified Binary Search | `SRC.BS.3`, `SRC.BS.4` |
| Bitwise XOR | `MAT.BT.2` |
| Top K Elements | `DS.HP.1` |
| K-way Merge | `DS.HP.2` |
| 0/1 Knapsack | `DP.KN` |
| Topological Sort | `GRA.TS` |
| Backtracking | `SRC.BT` |
| Monotonic Stack | `ARR.MS` |
| Multi-threaded | `TRK.CC` |
| Greedy | `SRC.GR` |
| Union Find | `DS.UF` |
| Trie | `DS.TRIE` |
| Dynamic Programming (various) | `DP.*` |

### 11.9 Unmapped inbox (workflow)

1. The audit reads the committed LeetCode reference list and uses authorized snapshots for sources with live metadata access. It compares those labels with the external mappings.
2. A tag with no mapping creates an `unmapped_items` row with the source, the tag, 5 sample problems, and an LLM-suggested node (never auto-applied).
3. The user (or Codex under review) resolves it: map to an existing node, create a new node (with the required fields), or mark "ignore" with a reason.
4. Resolutions are versioned in the seed files and applied by migration, so the catalogue is reproducible.

---

## 12. External sources and APIs

Research status key: **Seen** = the structure was seen in public documentation or open-source clients during the 2026-12-16 research session. **Memory** = written from general knowledge, not verified. **VERIFY** = Codex must confirm live before use.

### 12.1 Source summary

| Source | What it gives | Access | Official? | Limits / notes | Status |
|---|---|---|---|---|---|
| LeetCode references | reviewed number, title, link, and versioned static tag list | curated lists and manual link review | Static reference data | no automated access | Reviewed |
| Codeforces | problems with rating and tags, solve counts, user submissions | REST `https://codeforces.com/api/{method}` | **Yes** | at most 1 request per 2 seconds; anonymous access to public data | Seen |
| AtCoder Problems (kenkoooo) | problems, contests, estimated difficulty, user submissions | JSON files and v3 API at `https://kenkoooo.com/atcoder` | Community, unofficial | be gentle; no topic tags | Seen |
| CSES Problem Set | problem list by section | HTML pages `https://cses.fi/problemset/`; community metadata dataset on Hugging Face | No API found | scrape only if terms allow; prefer a one-time seed | Seen |
| cp-algorithms | article list by section, tags | `https://cp-algorithms.com/navigation.html`, `/tags.html`, GitHub repo `cp-algorithms/cp-algorithms` (markdown sources) | Open project, CC BY-SA 4.0 | attribute; link out | Seen |
| NeetCode | roadmap categories and the 150 list | website; no API found | No | maintain a seed CSV in the repo | Seen (categories) |
| Striver A2Z / TUF | sheet steps and lectures with problem links | website; no API found | No | user-maintained import; verify structure live | Seen (steps 1 to 9), Memory (10 to 18) |
| Sean Prashad LeetCode Patterns | questions grouped by pattern | GitHub `seanprashad/leetcode-patterns`; site `seanprashad.com/leetcode-patterns` | Open source | check for a JSON data file in the repo | Seen (existence) |
| Design Gurus / AlgoMaster pattern lists | pattern names and example problems | web pages | No | names only; do not copy text | Seen |
| Wikipedia / Wikidata | "List of algorithms" for completeness audit | MediaWiki API `https://en.wikipedia.org/w/api.php` | Yes | send a descriptive User-Agent | Memory, VERIFY |
| LLM provider (Anthropic API) | classification, extraction, problem generation | HTTPS API with server-side key | Yes | model name configurable; see 12.8 | Memory, VERIFY |

### 12.2 LeetCode link-only references

Use curated lists, existing owner-supplied IDs and manually opened problem links. Store only the number, title, and URL as external metadata, with a separate verification flag and any user-entered difficulty kept as a local practice label. A reference qualifies as verified after a person opens the problem link and confirms the displayed title and number. The app and audit use the committed section 11.2 list. Omit automated LeetCode access, account imports, GraphQL, and daily-challenge polling. Codeforces examples should have an official API match. Verified on-site CSES metadata and owner-approved original examples can also count toward a pattern's exercise set.

### 12.3 Codeforces API (official)

- Base: `https://codeforces.com/api/{methodName}`. Responses: JSON with `status` ("OK" or "FAILED"), `comment`, `result`.
- **Rate limit:** at most 1 request per two seconds; excess returns `FAILED` with comment "Call limit exceeded". A mirror host `mirror.codeforces.com` exists.
- Public data needs no key. Private data needs an API key and a SHA-512 signature (not needed for this app).
- `problemset.problems` (optional parameter `tags`, semicolon-separated) returns `result.problems[]` with `contestId`, `index`, `name`, `rating` (may be missing for unrated), `tags[]`, and `result.problemStatistics[]` with `solvedCount`. Join on (`contestId`, `index`). A recent community thread reports that this method works while some other methods are restricted; `VERIFY` current behavior.
- `user.status?handle=...` returns a user's submissions (`Memory`, `VERIFY`): lets the user import solved Codeforces problems by handle.
- Tag list (as seen on the problemset filter): 2-sat, binary search, bitmasks, brute force, chinese remainder theorem, combinatorics, communication, constructive algorithms, data structures, dfs and similar, divide and conquer, dp, dsu, expression parsing, fft, flows, games, geometry, graph matchings, graphs, greedy, hashing, implementation, interactive, math, matrices, meet-in-the-middle, number theory, probabilities, schedules, shortest paths, sortings, string suffix structures, strings, ternary search, trees, two pointers.
- Implementation: a rate-limited client with a single-flight queue (1 request per 2 seconds), exponential backoff on `FAILED`, and a cached snapshot refreshed at most once a day.

### 12.4 AtCoder Problems (kenkoooo, unofficial)

Static JSON resources seen in client code under `https://kenkoooo.com/atcoder/resources/`: `problems.json`, `contests.json`, `merged-problems.json` (detailed problems), `contest-problem.json`, and `problem-models.json` (estimated difficulties). A v3 API at `https://kenkoooo.com/atcoder/atcoder-api/v3/` exposes user submissions (for example `user/submissions?user=<id>&from_second=<unix>`), rankings and language lists. No topic tags exist, so AtCoder problems are mapped to patterns only via the user's own labels or the LLM suggestion. Use it for problem metadata and for importing a user's solved list. `VERIFY` current URLs and etiquette.

### 12.5 CSES

- Sections observed (section 11.4). Several public sources list per-section counts that differ (for example Introductory 19 vs 24, DP 19 vs 22 to 23), because the set has grown; the whole set is in the order of 300+ problems.
- No official API was found. Two options: (1) a one-time seed generated from a community metadata dataset (a Hugging Face dataset with fields `id`, `category`, `name`, `url` was seen), reviewed by hand; (2) an optional scraper of the public problem list page, only if CSES terms and robots.txt allow, run at most weekly.
- Problem URLs follow `https://cses.fi/problemset/task/<id>`.
- The "Sliding Window Problems" and "Additional Problems" sections appear in newer listings (`VERIFY`).

### 12.6 cp-algorithms

- Navigation page lists every article by section (verified 2026-12-16; sections in 11.5). Tag index at `/tags.html`. Source markdown in GitHub `cp-algorithms/cp-algorithms` under `src/`; RSS feed of created articles at `/feed_rss_created.xml`.
- Use: seed a "Learn this" link on each algorithm-type sub-pattern, and power the coverage audit at article level (each article title maps to a node).
- License: CC BY-SA 4.0; attribute and link. Do not republish articles.

### 12.7 Curated lists (NeetCode, Striver, Blind 75, Grind 75, Sean Prashad)

Because no stable APIs were found, treat these as **versioned seed files** in the repository:

```
/data/sheets/neetcode150.csv
/data/sheets/blind75.csv
/data/sheets/striver_a2z.csv
/data/sheets/cses.csv
/data/sheets/seanprashad.csv
```

Schema (CSV or JSON): `sheet, section, subsection, order, title, source, source_id, url, difficulty, tags, pattern_ids`. Each file records `retrieved_on`, `retrieved_from`, and `version` in a header comment. A "refresh sheet" command compares the file against the live page where scraping is permitted and produces a diff for human approval, never an automatic overwrite. The user can edit sheets in the app.

### 12.8 LLM provider (classification and generation)

- Use cases: (a) pattern and complexity extraction from pasted problem + code (section 15); (b) generating original problems from prompts (the user can also paste results produced elsewhere); (c) weekly report summaries.
- The API key lives in a server-side environment variable (or a local config file for a local-first build). Never ship it to the browser.
- Make the **model name configurable** (for example one cheap, fast model for classification and one stronger model for generation). `VERIFY` current model identifiers in the provider's documentation at build time.
- Use structured (JSON) output with a **closed vocabulary**: the model may only return slugs from the taxonomy; anything else must be returned as `unmapped` plus a free-text suggestion.
- Add a daily spend cap, a per-request timeout, and a "heuristic only" fallback so the app works without the LLM.
- Log every LLM call (prompt hash, model, tokens, latency) for cost review.

### 12.9 Wikipedia as a completeness cross-check

Optional: once per quarter, pull categories such as "Graph algorithms", "String algorithms", "Sorting algorithms", "Dynamic programming", "Computational geometry", "Number theoretic algorithms" and the "List of algorithms" page via the MediaWiki API, compare titles with node names and aliases, and report unmatched algorithms as candidates for the Unmapped inbox. This is an audit aid, not a source of problems.

### 12.10 Legal and ethical rules (summary)

1. Prefer official APIs (Codeforces) and open licenses (cp-algorithms, open-source sheets).
2. For unofficial endpoints: low rate, caching, honest User-Agent, easy off switch, and no storage of problem statements.
3. Never log in on the user's behalf or store third-party credentials.
4. If an endpoint is blocked or changes, degrade to the last snapshot and the seed files.
5. Respect attribution requirements and licenses.

---

## 13. Ingestion pipeline

### 13.1 Jobs

| Job | Frequency | Input | Output |
|---|---|---|---|
| `sync_codeforces_problems` | weekly | API | problems with rating and tags |
| `sync_atcoder_problems` | monthly | JSON files | problems with difficulty |
| `seed_cses` | on demand | dataset / scrape | problems by section |
| `seed_sheets` | on demand | CSV/JSON files | sheets and items |
| `coverage_audit` | nightly in CI and weekly in app | all above | report, unmapped inbox |
| `classify_unlabeled` | on demand | problems without a pattern | suggestions (not auto-applied) |
| `generate_weekly_report` | Sunday | attempts, reviews | report Markdown + JSON |
| `build_daily_card` | daily | settings, state | card |
| `build_revision` | Saturday | settings, state | 5 targets |

### 13.2 Job rules

- Idempotent: re-running a job never duplicates rows (natural keys: `(source, source_id)`).
- Every run writes an `import_jobs` row: started, finished, counts (inserted, updated, skipped, failed), error samples, source version or ETag.
- Snapshots: raw responses are stored in `source_snapshots` (compressed) so imports can be replayed offline.
- Mapping from external tags to nodes comes from `external_tag_map`; the importer **never** assigns patterns on its own from free text.
- Failures are isolated per source; one failing source never blocks the others.

### 13.3 Mapping a problem to patterns

Priority order, highest first:
1. **User label** (always wins).
2. **Curated sheet mapping** (seed files with `pattern_ids`).
3. **External tag mapping** (tables 11.2 and 11.3) producing candidate nodes with confidence by specificity (a tag like `sliding-window` is high confidence; `array` is low).
4. **LLM suggestion** constrained to the taxonomy, flagged `source=llm`, shown on the confirm screen only.

### 13.4 Seeding a first-run experience

On first run the app must be useful offline: load taxonomy, load the NeetCode 150, Blind 75 and a CSES list from seed files, show the Pattern Library, and offer to import the user's history through bulk paste.

---

## 14. Data model (SQL)

PostgreSQL-flavoured DDL; SQLite-compatible with minor type changes (use TEXT for JSON). Every user-owned table has `user_id`.

```sql
-- Taxonomy -------------------------------------------------------------
CREATE TABLE pattern_nodes (
  id              TEXT PRIMARY KEY,          -- 'ARR.SW.3'
  slug            TEXT UNIQUE NOT NULL,
  name            TEXT NOT NULL,
  kind            TEXT NOT NULL CHECK (kind IN ('domain','pattern','subpattern')),
  parent_id       TEXT REFERENCES pattern_nodes(id),
  knowledge_kind  TEXT,                      -- paradigm|technique|data_structure|algorithm|problem_family
  tier            INT CHECK (tier BETWEEN 1 AND 5),
  definition      TEXT,
  signals         JSONB,                     -- ["contiguous subarray", ...]
  brute_force     TEXT,
  optimization    TEXT,
  traps           JSONB,
  prerequisites   JSONB,                     -- ["ARR.TP.2", ...]
  aliases         JSONB,
  display_order   INT,
  active          BOOLEAN DEFAULT TRUE,
  track           TEXT DEFAULT 'core'        -- 'core' or 'TRK.*'
);

CREATE TABLE confusable_pairs (
  node_a TEXT REFERENCES pattern_nodes(id),
  node_b TEXT REFERENCES pattern_nodes(id),
  discriminator TEXT NOT NULL,
  PRIMARY KEY (node_a, node_b)
);

CREATE TABLE external_tag_map (
  source      TEXT NOT NULL,                 -- leetcode|codeforces|cses|neetcode|striver|cp_algorithms|grokking
  tag         TEXT NOT NULL,
  node_id     TEXT REFERENCES pattern_nodes(id),
  confidence  REAL DEFAULT 0.5,
  note        TEXT,
  PRIMARY KEY (source, tag, node_id)
);

CREATE TABLE unmapped_items (
  id           BIGSERIAL PRIMARY KEY,
  source       TEXT, tag TEXT,
  sample_problems JSONB, suggestion JSONB,
  status       TEXT DEFAULT 'open',          -- open|mapped|new_node|ignored
  resolution   TEXT, created_at TIMESTAMPTZ DEFAULT now()
);

-- Problems and sheets -------------------------------------------------
CREATE TABLE problems (
  id           BIGSERIAL PRIMARY KEY,
  user_id      BIGINT,                        -- null for shared catalogue rows
  source       TEXT NOT NULL,                 -- leetcode|codeforces|atcoder|cses|gfg|generated|pasted|other
  source_id    TEXT,                          -- 'LC:209', 'CF:1352C', 'CSES:1621'
  slug         TEXT,
  title        TEXT NOT NULL,
  url          TEXT,
  difficulty   TEXT,                          -- easy|medium|hard
  rating       INT,                           -- codeforces / atcoder estimate
  premium      BOOLEAN DEFAULT FALSE,
  statement_md TEXT,                          -- ONLY when the user pasted it or it is generated
  origin       TEXT DEFAULT 'catalogue',      -- catalogue|user_paste|generated
  created_at   TIMESTAMPTZ DEFAULT now(),
  UNIQUE (source, source_id, user_id)
);

CREATE TABLE problem_patterns (
  problem_id  BIGINT REFERENCES problems(id) ON DELETE CASCADE,
  node_id     TEXT REFERENCES pattern_nodes(id),
  role        TEXT CHECK (role IN ('primary','secondary')),
  label_source TEXT CHECK (label_source IN ('user','seed','tag_map','llm')),
  confidence  REAL,
  PRIMARY KEY (problem_id, node_id)
);

CREATE TABLE sheets (
  id BIGSERIAL PRIMARY KEY, name TEXT UNIQUE, description TEXT,
  version TEXT, retrieved_on DATE, retrieved_from TEXT, active BOOLEAN DEFAULT FALSE
);
CREATE TABLE sheet_items (
  id BIGSERIAL PRIMARY KEY, sheet_id BIGINT REFERENCES sheets(id),
  problem_id BIGINT REFERENCES problems(id),
  section TEXT, subsection TEXT, item_order INT
);

-- Practice ------------------------------------------------------------
CREATE TABLE attempts (
  id               BIGSERIAL PRIMARY KEY,
  user_id          BIGINT NOT NULL,
  problem_id       BIGINT REFERENCES problems(id),
  subpattern_id    TEXT REFERENCES pattern_nodes(id),   -- confirmed primary
  started_at       TIMESTAMPTZ, finished_at TIMESTAMPTZ,
  recognition_seconds INT,                    -- time to name the pattern
  total_minutes    INT,
  result           TEXT CHECK (result IN ('solved','solved_with_hints','needed_solution','abandoned')),
  hint_level       INT DEFAULT 0,             -- 0 none, 1 pattern label, 2 approach, 3 full solution
  brute_first      BOOLEAN,
  confidence       INT CHECK (confidence BETWEEN 1 AND 5),
  language         TEXT,
  code             TEXT,
  time_complexity  TEXT, space_complexity TEXT,
  notes            TEXT,
  guessed_node_id  TEXT REFERENCES pattern_nodes(id),
  guess_correct    BOOLEAN,
  context          TEXT CHECK (context IN ('sheet','pattern_ladder','daily_b','daily_a','surprise','revision','timed','free')),
  raw_paste        TEXT,                      -- original pasted text, immutable
  created_at       TIMESTAMPTZ DEFAULT now()
);

CREATE TABLE mistakes (
  id BIGSERIAL PRIMARY KEY, attempt_id BIGINT REFERENCES attempts(id),
  node_id TEXT REFERENCES pattern_nodes(id),
  category TEXT,                              -- boundary|pointer_order|state_update|complexity|edge_case|wrong_pattern|logic|syntax
  text TEXT
);

CREATE TABLE reviews (                         -- spaced repetition
  id BIGSERIAL PRIMARY KEY, user_id BIGINT, problem_id BIGINT REFERENCES problems(id),
  due_on DATE NOT NULL, interval_days INT, ease REAL DEFAULT 2.3,
  done_on DATE, outcome TEXT, source_attempt_id BIGINT REFERENCES attempts(id)
);

-- Daily card, surprise, revision -------------------------------------
CREATE TABLE daily_cards (
  id BIGSERIAL PRIMARY KEY, user_id BIGINT, local_date DATE, goal_preset TEXT,
  status TEXT, created_at TIMESTAMPTZ DEFAULT now(), UNIQUE (user_id, local_date)
);
CREATE TABLE daily_card_items (
  id BIGSERIAL PRIMARY KEY, card_id BIGINT REFERENCES daily_cards(id),
  slot TEXT CHECK (slot IN ('A','B','C')),
  node_id TEXT REFERENCES pattern_nodes(id),
  problem_id BIGINT REFERENCES problems(id),
  status TEXT, started_at TIMESTAMPTZ, completed_at TIMESTAMPTZ,
  attempt_id BIGINT REFERENCES attempts(id), hint_level_used INT DEFAULT 0
);
CREATE TABLE surprise_events (
  id BIGSERIAL PRIMARY KEY, user_id BIGINT, problem_id BIGINT REFERENCES problems(id),
  mode TEXT, weight REAL, guessed_node_id TEXT, guess_correct BOOLEAN,
  seconds_to_guess INT, attempt_id BIGINT REFERENCES attempts(id), shown_at TIMESTAMPTZ DEFAULT now()
);
CREATE TABLE recognition_drills (
  id BIGSERIAL PRIMARY KEY, user_id BIGINT, target_node_id TEXT,
  shown_problem_ids JSONB, chosen_problem_id BIGINT, correct BOOLEAN, seconds INT,
  created_at TIMESTAMPTZ DEFAULT now()
);
CREATE TABLE revisions (
  id BIGSERIAL PRIMARY KEY, user_id BIGINT, week_start DATE, status TEXT
);
CREATE TABLE revision_items (
  id BIGSERIAL PRIMARY KEY, revision_id BIGINT REFERENCES revisions(id),
  node_id TEXT REFERENCES pattern_nodes(id), mode TEXT CHECK (mode IN ('resurface','fresh')),
  problem_id BIGINT REFERENCES problems(id), attempt_id BIGINT REFERENCES attempts(id), status TEXT
);

-- Generated problem sets ---------------------------------------------
CREATE TABLE ladder_slots (
  id BIGSERIAL PRIMARY KEY, user_id BIGINT, node_id TEXT REFERENCES pattern_nodes(id),
  level TEXT CHECK (level IN ('L1','L2','L3','L4','L5','TIMED')), slot_index INT,
  problem_id BIGINT REFERENCES problems(id), status TEXT
);

-- Ops ------------------------------------------------------------------
CREATE TABLE import_jobs (id BIGSERIAL PRIMARY KEY, job TEXT, started_at TIMESTAMPTZ, finished_at TIMESTAMPTZ,
  inserted INT, updated INT, skipped INT, failed INT, errors JSONB, source_version TEXT);
CREATE TABLE source_snapshots (id BIGSERIAL PRIMARY KEY, source TEXT, fetched_at TIMESTAMPTZ, payload BYTEA, etag TEXT);
CREATE TABLE settings (user_id BIGINT PRIMARY KEY, data JSONB);
CREATE TABLE llm_calls (id BIGSERIAL PRIMARY KEY, purpose TEXT, model TEXT, prompt_hash TEXT,
  input_tokens INT, output_tokens INT, latency_ms INT, created_at TIMESTAMPTZ DEFAULT now());
CREATE TABLE tracks (id TEXT PRIMARY KEY, name TEXT, enabled BOOLEAN DEFAULT FALSE);  -- future non-DSA tracks
```

Indexes: `attempts(user_id, problem_id, created_at)`, `attempts(subpattern_id, created_at)`, `reviews(user_id, due_on)`, `problem_patterns(node_id)`, `problems(source, source_id)`, GIN on `pattern_nodes.signals` and `aliases` for search.

---

## 15. Paste-and-parse and LLM extraction spec

### 15.1 Single-problem paste format (labelled)

````
TITLE: Spike Control
SOURCE: original | LeetCode 209 | CSES 1621 | Codeforces 1352C | Striver A2Z | other
PATTERN: Sliding Window
SUBPATTERN: Multi-constraint window
DIFFICULTY: Medium
LANGUAGE: C++
RECOGNITION: 4m          (optional: time to name the pattern)
TIME: 35m                (optional: total solve time)
HINTS: 0                 (optional: hint level 0..3)
CONFIDENCE: 3            (optional: 1..5)
DESCRIPTION:
<problem text, any length>
CODE:
```cpp
<code>
```
NOTES:
<free text: bugs hit, what I learned>
````

Parsing rules:
- Header fields are `KEY: value` lines before the first multi-line section. Keys are case-insensitive; unknown keys are kept in `extra`.
- Multi-line sections start at `DESCRIPTION:`, `CODE:`, `NOTES:` on their own line. A section ends at the next section header.
- The code section may be fenced or unfenced; strip one outer fence; detect the language from the fence tag, the `LANGUAGE:` field, or heuristics (`#include` means C++, `def ` means Python, `function`/`=>` means JavaScript, `public static` or `class Solution` with Java syntax means Java).
- `PATTERN` and `SUBPATTERN` are matched against node names, slugs and aliases (case-insensitive, punctuation-insensitive, fuzzy match with a threshold). Anything not matched goes to the confirm screen as "unmatched".
- Durations accept `45s`, `4m`, `1h20m`, plain numbers as minutes.
- Missing fields are filled by heuristics, then optionally by the LLM, then left blank for the user.

### 15.2 Bulk paste (10 generated problems)

Delimiter: a line containing only `=====` or `### Problem N`. Each block is parsed as a single-problem paste; statement-only blocks (no code) create problems with status `generated`. The block order maps to ladder slots (L1, L1, L2, L2, L2, L3, L3, L4, L5, TIMED).

### 15.3 Free paste (no labels)

If no header is found, treat the whole text as: first line is the title, text up to the first code-like block is the description, the first code-like block is the code, the rest is notes. Then rely on heuristics and the LLM.

### 15.4 Heuristic detection (no LLM needed)

- **Language** as above.
- **Complexity hints** from code: nested loops, sort calls, recursion without memo, `unordered_map`, `priority_queue`, binary search loops.
- **Pattern hints** from code: two indices `l`, `r` moving with a `while` (two pointers or window), `deque` or monotonic stack idioms, `dp[` arrays, `memo`, `visited` with queue (BFS), `heapq`/`priority_queue`, `parent[]` with `find`/`union` (DSU), bit operators, `mid = ...` loops (binary search), recursion with a `path` list and undo (backtracking).
- **Statement hints** from section 10.3 (signal dictionary): count weighted matches per node.
- Output: ranked candidates with scores; never auto-saved.

### 15.5 LLM extraction contract

Send: title, description, code, language, the closed vocabulary (list of `{id, slug, name}` for all active sub-patterns), and instructions to answer in JSON only. Expected response:

```json
{
  "title": "string",
  "primary_subpattern": "ARR.SW.9",
  "secondary_subpatterns": ["ARR.SW.3"],
  "difficulty": "easy|medium|hard",
  "language": "cpp",
  "time_complexity": "O(n)",
  "space_complexity": "O(1)",
  "statement_signals": ["contiguous", "longest", "at most one spike"],
  "constraints_detected": {"n_max": 100000, "values": "non-negative"},
  "bugs_or_risks": [
    {"category": "boundary", "text": "uses > instead of >= for the spike threshold"}
  ],
  "brute_force_one_line": "try every start and end and check both rules",
  "confidence": 0.82,
  "unmapped_suggestion": null
}
```

Validation: reject if a returned id is not in the taxonomy; if `confidence < 0.5` show "low confidence"; if the call fails or times out, fall back to heuristics silently and show only a small banner. Store the raw response in `llm_calls` metadata (hash) and the parsed result in the attempt draft, never auto-committed.

### 15.6 Confirm screen (required)

Fields: title, source, source id, primary sub-pattern (searchable dropdown over the taxonomy), secondary sub-patterns (multi-select), difficulty, language, complexities, recognition time, total time, hint level, confidence, brute-first checkbox, mistakes (add category + text), notes. Buttons: Save, Save and schedule review, Discard. A diff view shows what changed from the parser's suggestion.

---

## 16. Selection and scheduling algorithms

All selection is **deterministic given a seed** for testing and random in production. All inputs come from tables above.

### 16.1 Pattern of the Day (Slot A)

Candidate set: active core Tier 1 to 3 sub-patterns with a trap and three distinct verified canonical examples. Exclude any chosen in the last 7 days. Apply the same readiness rule to a focus override. Show a clear empty state if no candidate qualifies.

```
score(n) = 0.40 * weakness(n)
         + 0.20 * staleness(n)
         + 0.15 * coverage_gap(n)
         + 0.15 * prerequisite_ready(n)
         + 0.10 * novelty(n)
```
- `weakness`: 1 - pattern_strength (section 17.1), clamped to [0,1]; for never-attempted nodes use 0.5.
- `staleness`: min(days since last attempt in the node, 60) / 60.
- `coverage_gap`: fraction of the node's ladder slots not yet solved.
- `prerequisite_ready`: 1 if all prerequisite nodes have strength >= 0.5, else 0.2 (still allowed, lower priority).
- `novelty`: 1 if never attempted else 0.
Pick by weighted random using `score^2` as weights from the top 10 candidates. Respect a user-set "focus pattern" override.

### 16.2 DSA Problem of the Day (Slot B)

1. If a focus topic or active sheet exists: next unsolved item by `(section order, item order)`.
2. Else: choose the unsolved sheet item whose primary node has the highest weakness among items within the next 20 positions.
3. If the sheet is finished: pick an unsolved problem from the weakest pattern's ladder.
4. Never repeat a problem already solved unless nothing else exists.

### 16.3 Saturday revision (5 targets)

Candidate nodes: those with at least one attempt in the last 90 days, plus nodes lagging behind on the active sheet.
```
revision_score(n) = 0.35 * weakness(n)
                  + 0.25 * staleness(n)
                  + 0.20 * failure_rate(n)         -- share of attempts needing hints/solution in last 60 days
                  + 0.10 * sheet_lag(n)            -- sheet items in n not yet solved / total
                  + 0.10 * confusion(n)            -- misclassification rate from drills and surprise guesses
```
Select 5 distinct nodes, with at most 2 from the same domain; for each choose mode:
- `resurface` if the node has a solved problem unseen for 14+ days (prefer lowest confidence),
- else `fresh` (copy prompt, paste problem, solve).
If fewer than 5 candidates exist, fill with random core nodes.

### 16.4 Spaced repetition

Start the schedule after the first solved attempt. Later attempts update the schedule using the recorded local date.

```
intervals (days): [3, 7, 14, 30, 60, 120]
on first solve (including with hints): stage = 0; next_due = today + 3
stage is capped at 5
success = result in ('solved') and confidence >= 3 and hint_level == 0
on success: stage = min(stage + 1, 5); next_due = today + intervals[stage]
on other solved outcome (hints, low confidence, or missing confidence): stage = max(stage - 1, 0); next_due = today + intervals[stage]
on fail (needed_solution or abandoned): stage = 0; next_due = today + 1
```
A review is "due" when `due_on <= today`. Due reviews boost Surprise weight by 2 (section 7.2) and appear in a "Due today" list. Include a unit test table of histories and expected `next_due`.

### 16.5 Surprise Me

As specified in section 7 (weights, modes, cooldown, reveal rules).

### 16.6 Streaks

- Daily-goal streak: consecutive local dates with `daily_cards.status = 'complete'`, using the configured goal preset, plus freezes.
- Surprise streak: consecutive dates with a Slot C item completed.
- Pattern breadth streak (optional): number of distinct domains touched this week.

---

## 17. Analytics definitions

### 17.1 Pattern strength (per sub-pattern, 0 to 1)

Use the last 90 days with exponential decay (half-life 30 days) on attempts in the node:
```
success_rate      = weighted share of attempts with result 'solved' and hint_level == 0
confidence_norm   = weighted mean of confidence / 5
recognition_score = weighted share of attempts with recognition_seconds <= 120
                    (use 1 - min(median_recognition_seconds, 600) / 600 if you prefer a continuous form)
volume_factor     = min(number_of_attempts / 6, 1)
recency_factor    = exp(-days_since_last_attempt / 45)

strength = volume_factor * (0.35 * success_rate + 0.25 * confidence_norm + 0.25 * recognition_score) + 0.15 * recency_factor
```
Pattern-level and domain-level strength are the mean of child sub-pattern strengths weighted by tier. Show the formula in the UI (tooltip). All values are recomputable from raw `attempts`.

### 17.2 Other metrics

| Metric | Definition |
|---|---|
| Recognition time | median `recognition_seconds` per node, trend over weeks |
| Guess accuracy | share of Surprise and drill guesses that were correct, per node |
| Confusion matrix | rows = true node, columns = guessed node, from drills, surprise guesses and confirmed LLM-vs-user corrections |
| Relapse rate | share of reviews failed after an earlier success on the same problem |
| Time per problem | median `total_minutes` by difficulty and by node |
| Brute-first rate | share of attempts with `brute_first = true` |
| Hint dependence | mean `hint_level` per node |
| Mistake frequency | count by `category` and by node |
| Coverage | nodes with at least 1 solved attempt / active nodes, per domain |
| Sheet progress | solved / total per sheet, section and subsection |
| Staleness list | nodes sorted by days since last attempt where strength > 0.4 |
| Heatmap | attempts per local date |
| Weekly volume | problems solved, new vs resurfaced |

### 17.3 Weekly report (generated Sunday)

Sections: summary (days active, problems solved, new vs resurfaced); patterns improved and patterns that slipped (strength delta); recognition time change; top 3 mistake categories with examples from the user's own notes; confusable pairs that were confused this week; revision results; due reviews next week; suggested focus for next week (the three highest revision scores); sheet progress. Output as Markdown and JSON; send as in-app view and optional email.

### 17.4 Honesty rules

- Show sample sizes ("based on 4 attempts") whenever a metric uses fewer than 5 data points.
- Never show a strength score for a node with zero attempts; show "not started".
- No gamified points that cannot be traced to raw events.

---

## 18. Prompt templates

Keep prompts **short, general and plain prose**. The app fills the placeholders in `{{double braces}}`. A "detailed" toggle may append constraints; the default stays short.

**T1. Ten original problems for a sub-pattern**
> Write 10 original story-style coding problems, in the style of a company online assessment, that each need the idea of {{subpattern}} within {{pattern}}. Do not copy or lightly reword problems from any platform. For each problem give a title, the statement, input and output format, constraints and one example, with no solutions and no hints. Order them from easy to hard: two basic ones, three variations, two disguised in a story, one that looks like this pattern but is not, one that combines it with another pattern, and one timed-style problem. Separate the problems with a line containing only =====.

### Return log included with each generated problem

Append the following instructions to T1 for both in-app generation and copied prompts.

> Include one ready-to-fill return log for each problem. Use the labelled format below. Fill TITLE and DESCRIPTION with that problem's title and complete statement, including its constraints, input/output format, and example. Set SOURCE to generated. The app supplies a stable PROBLEM_ID and SLOT_INDEX for each requested slot. Repeat those values exactly so returning a log attaches an attempt to the same problem. Leave all performance fields and CODE and NOTES empty for the learner. The learner fills these after solving and copies the log back into the app. Keep each log inside its corresponding problem block and separate the ten problem blocks with a line containing only =====. Each block contains exactly one title and description. Keep pattern labels out of the return log so trap and recognition exercises preserve their challenge.

````text
PROBLEM_ID: {{problem_id}}
SLOT_INDEX: {{slot_index}}
TITLE: {{generated_title}}
SOURCE: generated
DIFFICULTY:
LANGUAGE:
RESULT:
RECOGNITION:
TIME:
HINTS:
CONFIDENCE:
DESCRIPTION:
{{complete_generated_statement}}
CODE:
NOTES:
````

The app substitutes problem and slot identifiers before sending the prompt. The model fills the title and statement. The learner records RESULT as solved, solved_with_hints, needed_solution, or abandoned. Durations follow section 15.1, HINTS accepts 0 through 3, and CONFIDENCE accepts 1 through 5. CODE accepts a pasted solution and NOTES accepts a written trace or explanation.

Extend the parser to recognize PROBLEM_ID, SLOT_INDEX, and RESULT. Resolve supplied identifiers against the current user's imported problem set and show unresolved identifiers on the confirm screen. A blank RESULT keeps the import as generated. Require the learner to confirm an outcome before creating an attempt. Empty fields remain unknown. Repeated imports reuse problem records, and repeated saves use an idempotency key. Genuine re-attempts create separate attempts. Confirm the actual primary sub-pattern after solving, especially for traps and combined-pattern slots. Add parser fixtures for a blank generated log, a completed log, an unresolved identifier, and a repeated import.

Both generation routes fill the same ladder. Generate 10 problems calls the configured hosted model and imports validated drafts. Copy prompt lets the learner generate externally and use Paste problems to import the same format.

**T2. More test cases**
> Here is a problem statement. Give me extra test cases as a table with the input, the expected answer, and what each case tests, including edge cases. No code and no hints.

**T3. Hint only**
> Give me only a hint for this problem, not the answer. Tell me what to think about first, in a few sentences.

**T4. Review my code**
> Review my code for this problem. Point out bugs and boundary mistakes without rewriting it, and keep my structure.

**T5. Saturday revision (fresh mode)**
> Give me one original medium-difficulty problem for each of these topics: {{list_of_subpatterns}}. Statement, input and output format, constraints and one example only. No solutions or hints. Separate them with a line containing only =====.

**T6. Pattern of the day problem**
> Give me one original problem on {{subpattern}}, medium difficulty. Statement, constraints and one example only.

**T7. Trap problem**
> Write one original problem that looks like it needs {{pattern}} but actually needs {{alternative_pattern}}. Give the statement, constraints and one example only. Do not name either pattern.

**T8. Explain the pattern after I solve**
> I solved this problem with {{my_pattern}}. Tell me in a few sentences whether that was the best pattern, what clues in the statement pointed to it, and what similar problems would look like.

**T9. Classify a paste (used by the app's own LLM call, not copied by the user)**
> You are given a problem statement and solution code. Choose the single best sub-pattern and up to two secondary ones from the provided list only, estimate difficulty and complexities, and list likely bugs. Answer as JSON matching the given schema. If nothing fits, say so and suggest a name instead of inventing an id.

---

## 19. Architecture, tech stack, API endpoints

### 19.1 Original stack alternatives (historical)

The current V1 implementation follows the decisions at the top of this plan.

The user works in JavaScript and Python daily, so either stack below is comfortable.

**Option A: TypeScript full stack (recommended for speed)**
- Frontend: React with a component library, or Next.js; local state with a query cache.
- Backend: Node.js (Fastify or Next.js route handlers) with a typed ORM (Prisma or Drizzle).
- Database: SQLite for local/single-user (file-based, trivial backup), Postgres when hosted.
- Jobs: a lightweight scheduler where server-side work is needed for sync, daily card, Saturday revision, weekly report.
- Notifications: web push plus optional email; local notifications if packaged as a desktop/PWA app.

**Option B: Python backend + web frontend**
- FastAPI, SQLAlchemy, APScheduler for jobs; React frontend. Better if the data and LLM work grows heavy.

**Option C: Local-first PWA**
- IndexedDB (Dexie) with a sync-less design, background sync for jobs, JSON export. Simplest to host, hardest for scheduled jobs when the app is closed.

Cross-cutting requirements: TypeScript types generated from the schema, migrations from day one, ESLint/Prettier or Ruff, unit tests for all algorithms in section 16, Playwright for the key flows, CI that runs tests and the coverage audit.

### 19.2 Module layout

```
/apps/web            UI
/apps/api            HTTP API + jobs
/packages/core       selection, scheduling, scoring (pure functions, fully unit tested)
/packages/taxonomy   seed loader, validators, audit
/packages/parser     paste parser + heuristics + LLM adapter
/packages/sources    leetcode, codeforces, atcoder, cses, sheets clients
/data/taxonomy       YAML seed files per domain
/data/sheets         CSV/JSON sheets
/tests/fixtures      paste fixtures, attempt histories
/docs                RESEARCH_NOTES.md, ADRs
```

Pure logic in `core` must not touch the network or the clock directly (inject `now()` and a random seed).

### 19.3 HTTP API (REST, JSON)

| Method and path | Purpose |
|---|---|
| `GET /api/taxonomy` | full tree (cached, ETag) |
| `GET /api/taxonomy/:id` | node with signals, traps, canonical problems, user progress |
| `GET /api/search?q=` | search nodes and problems |
| `POST /api/paste/parse` | parse a paste, returns draft fields and candidates (no save) |
| `POST /api/attempts` | save a confirmed attempt (creates/updates problem, schedules review) |
| `PATCH /api/attempts/:id` | edit |
| `GET /api/problems/:id` | problem with attempts |
| `GET /api/sheets`, `GET /api/sheets/:id` | sheets and progress |
| `POST /api/sheets/import` | import CSV/JSON |
| `GET /api/daily` | today's card (creates if missing) |
| `POST /api/daily/regenerate` | explicit regenerate (logged) |
| `POST /api/daily/items/:id/start`, `/skip`, `/complete` | state changes |
| `POST /api/surprise` | body: mode; returns problem payload **without** pattern labels |
| `POST /api/surprise/:id/guess` | store the pattern guess |
| `GET /api/revision/current` | Saturday set |
| `POST /api/revision/:id/items/:itemId/complete` | finish an item |
| `GET /api/reviews/due` | due reviews |
| `GET /api/analytics/overview`, `/patterns`, `/confusion`, `/heatmap` | dashboards |
| `GET /api/reports/weekly/:weekStart` | report |
| `GET /api/prompts/:templateId?node=...` | filled prompt text |
| `POST /api/sync/:source` | trigger a source sync (rate limited) |
| `GET /api/audit/coverage` | coverage report |
| `GET /api/unmapped`, `PATCH /api/unmapped/:id` | inbox |
| `GET /api/export?format=json|md|csv`, `POST /api/import` | backup and restore |
| `GET/PUT /api/settings` | settings |

Rules: idempotency keys on `POST /api/attempts`; the Surprise payload must be built by a function that cannot see the pattern label until a guess or reveal; all list endpoints paginate.

### 19.4 Security and privacy

Single-user first but still: store the LLM key server-side only; never log pasted code to third parties except through the configured LLM call; allow "LLM off" mode; encrypt backups if the user sets a passphrase; no third-party analytics.

---

## 20. UI/UX screens

1. **Home / Daily Card:** three tiles (A Pattern of the Day, B DSA Problem, C Surprise), streak, due reviews count, quick "Paste a solved problem" button. Tile C is visually "locked" until tapped.
2. **Pattern Library:** domain grid, search box, filters (tier, status, track). Strength bars on every node.
3. **Pattern page:** definition, signals, brute force and optimization lines, sub-pattern list with status chips, traps, confusable partners.
4. **Sub-pattern page (Pattern Studio):** ladder of 10 slots, "Copy prompt for 10 problems" button, paste box, mistakes log, canonical problems with links, recognition drill button.
5. **Problem page:** statement, attempts timeline, code tabs per attempt, mistakes, review schedule, "Solve again" button.
6. **Paste screen:** large text area, format helper, instant parse preview, then the confirm screen (section 15.6).
7. **Surprise screen:** statement, timer, "What pattern is this?" dropdown, hint ladder, paste-your-solution box, then reveal comparison.
8. **Sheets:** list of sheets, progress bars, section accordion, item rows with status; "open in logger" action.
9. **Revision (Saturday):** five cards with mode chips, prompt buttons, completion summary.
10. **Analytics:** heatmap, strength radar by domain, trend lines, confusion matrix, mistake bars, staleness list.
11. **Weekly report view** with export.
12. **Unmapped inbox and Coverage audit** (admin).
13. **Settings:** goal preset, schedule, reminders, sources toggles, prompt template editor, export/import.

UX rules: keyboard shortcuts for paste and save; dark mode; every screen usable on a phone; undo for the last save; no modal chains longer than 2 steps; large timers; show "why this was chosen" on every auto-selected item (for example "weak spot: recognition time 7 min").

---

## 21. Phases and acceptance tests

### Phase 0: Research and plan (Codex)
Deliver `RESEARCH_NOTES.md` (section 22 checklist), a data-model review, an ADR for the stack, and a task breakdown. **Gate:** user approves.

- [Research notes and verification gaps](docs/RESEARCH_NOTES.md)
- [Data-model review](docs/DATA_MODEL_REVIEW.md)
- [Android and TypeScript architecture decision](docs/adr/0001-android-offline-first.md)
- [Phase 1 implementation breakdown and acceptance checks](docs/PHASE_1_PLAN.md)

### Phase 1: Usable core (target 1 to 2 weeks)
- Taxonomy seed files for all domains (section 9) and the seeding script, validators and audit (section 11.1 items 7 and 8 at minimum).
- Pattern Library and sub-pattern pages.
- Paste-and-parse logger with the labelled format, heuristics, and confirm screen (LLM optional).
- Attempts, problems, mistakes log, copy-prompt buttons (T1 to T8).
- Export JSON and Markdown.
**Acceptance:** all fixtures in Appendix B parse; the taxonomy loads with zero validation errors; the app works offline; a full paste to save takes under 30 seconds.

### Phase 2: Sheets and the Daily Card
- Sheet import, NeetCode 150, Blind 75, CSES seed, sheet progress.
- Daily Card with slots A, B, C, streak rules, and the recognition drill.
- Surprise Me with modes, weights, reveal rules and tests (section 7.7).
**Acceptance:** card stability; Surprise unit tests; no pattern label in the reveal payload before submission (automated test).

[Android implementation and verification](docs/PHASE_2_ACCEPTANCE.md)

### Phase 3: Revision and spaced repetition
- Reviews scheduler (16.4), due list, Saturday revision, notifications.
**Acceptance:** deterministic scheduling tests; Saturday set contains 5 distinct nodes.

[Android implementation and verification](docs/PHASE_3_ACCEPTANCE.md)

### Phase 4: Analytics and reports
- Strength scores, confusion matrix, heatmap, weekly report, staleness list.
**Acceptance:** every metric recomputes identically from raw attempts; sample-size warnings appear.

[Metrics, recompute commands, and acceptance checks](docs/PHASE_4_ACCEPTANCE.md)

### Phase 5: External sync and coverage
- Codeforces and AtCoder metadata sync with caching and rate limits; unmapped inbox; scheduled coverage audit; LLM extraction with closed vocabulary.
**Acceptance:** the audit reports zero unmapped tags against the static LeetCode reference list and the live Codeforces list (or lists each remaining item); rate-limit tests pass (no more than 1 Codeforces request per 2 seconds); app degrades gracefully with network off.

[Implementation and acceptance](docs/PHASE_5_ACCEPTANCE.md)

### Test checklist (cross-cutting)
- Unit: scoring, selection, scheduling, parser, fuzzy matching.
- Property tests: surprise cooldown; review stages never negative; card regeneration is idempotent.
- E2E: paste to save; daily card flow; surprise guess and reveal; Saturday revision.
- Data: seed integrity (unique ids, parents exist, prerequisites resolve, canonical problems have source ids).

---

## 22. Research tasks for Codex (checklist)

Record each result in `RESEARCH_NOTES.md` with URL, date, outcome.

**A. External APIs**
- [x] Review LeetCode terms and audit the committed reference tags. Omit automated LeetCode endpoint checks and polling from V1.
- [ ] Codeforces: call `problemset.problems`; confirm fields; fetch the live tag list; confirm the 1-request-per-2-seconds rule on the current API help page; check `user.status` behavior.
- [ ] AtCoder Problems: confirm resource URLs and any usage guidance.
- [ ] CSES: confirm the current section list and counts; check robots.txt and terms; evaluate the community metadata dataset license.
- [ ] cp-algorithms: confirm the navigation list and license; check the repository layout for article-level metadata.
- [ ] Striver A2Z / TUF: confirm the current step and lecture structure; decide on a user-maintained CSV.
- [ ] NeetCode: confirm the 150 and any larger lists; confirm category names and counts.
- [ ] Sean Prashad patterns repo: check for a machine-readable question file and its license.
- [ ] Design Gurus and AlgoMaster pattern lists: record the exact pattern names (names only).

**B. Taxonomy quality**
- [ ] Run the coverage audit and list unmapped tags.
- [ ] For every sub-pattern lacking 3 canonical problems, propose candidates from permitted metadata or manually reviewed references, flagged for the user's review.
- [ ] Review LeetCode references used for canonical coverage by opening each problem link and checking the displayed number and title.
- [ ] Review the confusable pairs (section 10.4) and add pairs found in the user's real confusion data later.
- [ ] Cross-check the catalogue against Wikipedia algorithm categories (section 12.9) and list gaps.

**C. Product**
- [ ] Prototype the paste parser against the fixtures and report accuracy.
- [ ] Prototype the LLM extraction with a small sample; report cost per paste.
- [ ] Evaluate SQLite vs Postgres for the expected data size (tens of thousands of rows).
- [ ] Propose notification delivery options for a local-first build.

**D. Deliverables**
- [ ] `RESEARCH_NOTES.md`, ADRs, seed files, migration scripts, test suites, a README with run instructions, and a short "how I would extend the taxonomy" guide.

---

## 23. Risks and open questions

**Risks**
| Risk | Mitigation |
|---|---|
| Unofficial endpoints change or block | caching, snapshots, seed files, graceful degradation |
| Wrong auto-labels corrupt analytics | confirm screen, label provenance, closed vocabulary |
| Taxonomy too large to be usable | tiers, "core" vs "advanced" filter, show only unlocked nodes by default |
| User stops logging | 30-second paste flow, one daily nudge, bulk paste for backlog |
| Scope creep | phases with gates; tracks table keeps other topics out of v1 |
| Copyright | store metadata only; user pastes their own statements; originals for generated problems |
| LLM cost or outage | heuristic fallback, spend cap, caching of repeated pastes |

**Open questions for the user (Codex should ask only these)**
1. Web app, desktop app, or mobile-first for version 1?
2. Single user forever, or multi-user later?
3. Is LLM-assisted classification worth the cost at first, or manual tagging plus heuristics?
4. Which sheet is primary: Striver A2Z, NeetCode 150, or a custom list?
5. Daily goal preset: A + B, or all three?
6. Preferred languages for stored solutions (C++, Python, JavaScript)?
7. Notification channel: email, push, or both?
8. Should optional tracks (SQL, concurrency, JS) be enabled at all?

---

## Appendix A. Canonical practice order (suggested default roadmap)

A default order so the "Pattern of the Day" has a sane start when there is no history. Codex implements it as `suggested_order` on nodes.

1. `ARR.AH`, `ARR.TP`, `ARR.PS`, `ARR.SW`, `ARR.FS`
2. `ARR.ST`, `ARR.MS`, `SRC.BS`, `SRC.IV`, `SRC.GR`
3. `DS.LL`, `DS.TR`, `DS.BST`, `GRA.RP`, `GRA.BF`, `GRA.DF`
4. `SRC.BT`, `DS.HP`, `DS.UF`, `DS.TRIE`, `GRA.TS`
5. `DP.LN`, `DP.KN`, `DP.GD`, `DP.SQ`, `DP.LS`
6. `GRA.SP`, `GRA.MS`, `DP.IN`, `DP.TR`, `DP.BM`, `DP.ST`, `MAT.BT`, `MAT.NT`, `MAT.CB`
7. `STR.MT`, `STR.HS`, `QRY.SG`, `QRY.BT`, `GRA.CN`, `GRA.FL`, `DP.OP`, `STR.SF`, `MAT.GE`, `MAT.GT`

---

## Appendix B. Fixtures from the user's own practice (original problems)

These are original problems created for this learner and useful as parser and drill fixtures. They are not copies of any platform problem.

### B1. Hill Emergency Posts (original, interval stabbing)
Two arrays of length N: heights `h[i]` of hill points and reach `d[i]`. A hurt climber at point `i` must reach an emergency post within `d[i]` steps (assumed both directions). Posts can only be placed on valley points (`h[i] <= h[i-1]` and `h[i] <= h[i+1]`, ends compare with one neighbour). Find the minimum number of posts, or -1 if impossible.
- Node: `SRC.GR.2` (primary), `SRC.IV.6`, `SRC.IV.7` (secondary).
- Method: each point becomes an interval `[i-d[i], i+d[i]]`; sort by right end; place each post at the rightmost valley not beyond the right end; O(N) by bucketing right ends and precomputing last valley.
- Tests: `h=[1,2,2,3,4,4]`, `d=[1,2,1,0,0,0]` gives -1; `h=[5,3,4,2,6,1,7]`, `d=[1,1,1,1,1,1,1]` gives 3; `h=[4,3,5,6,7]`, `d=[4,3,2,3,4]` gives 1.

### B2. Spike Control (original, multi-constraint window)
Load readings `r[i]`; a reading >= 5 is a spike. A period is safe if it has at most 1 spike and total load <= 14. Find the longest safe period (0 if none).
- Node: `ARR.SW.9` (primary), `ARR.SW.2`.
- Tests: `[4,1,6,2,7,3,1]` gives 4; `[1,2,3,4,1]` gives 5; `[5,5,5]` gives 1; `[4,4,4,4,4]` gives 3; `[2,2,2,2,2,2,2,2]` gives 7; `[10,3,2,9,1,1,1]` gives 5; `[1,6,1,1,6,1,1,1,6]` gives 6; `[15,1,1]` gives 2; `[20,30]` gives 0.
- Known pitfalls (mistakes-log seeds): `>` vs `>=` on the spike threshold; `>=` vs `>` on the sum limit; `left < right` instead of `left <= right` so single bad elements stay; `if` instead of `while` when shrinking.

### B3. Duplicate Pairs (original, fixed window with derived count)
Customer type `a[i]` per day. For every window of exactly K days, count types that appear exactly twice. Report the maximum over windows (0 if none).
- Node: `ARR.SW.10` (primary), `ARR.SW.1`.
- Constraints: 1 <= K <= N <= 1e5, 1 <= a[i] <= 1e5.
- Tests: `[1,2,1,2,3,3]`, K=4 gives 2; `[1,2,3,4]`, K=2 gives 0; `[5,5]`, K=2 gives 1; `[1,1,1,1]`, K=4 gives 0; `[1,1,1,2,2]`, K=3 gives 1; `[1,1,1,2,2]`, K=5 gives 1; `[7,7,8,8,7]`, K=4 gives 2; `[3,3,3,3,3,3]`, K=2 gives 1; `[1,2,1,3,1,2,3]`, K=5 gives 2; `[4,4,5,5,6,6]`, K=6 gives 3; `[9]`, K=1 gives 0; `[1,2,2,1,1,2,2]`, K=4 gives 2.
- Method: keep `freq` and `pairs`; on each change of one element, subtract 1 if its frequency was 2 before, apply the change, add 1 if it is 2 after.
- Known pitfalls: only handling "becomes 2" and forgetting "leaves 2" (2 to 3) and "returns to 2" (3 to 2); doing `l++` before the after-check so the check hits the wrong element; recording the answer before the window reaches size K.

### B4. Ring Road Lamps (original, circular fixed window)
N lamps on a circle, `s[i]` is 1 (on) or 0 (off). Choose exactly K consecutive lamps (wrapping allowed); find the minimum number of off lamps in such a stretch.
- Node: `ARR.SW.8` (primary), `ARR.SW.1`.
- Tests: `[1,0,0,1,0,1,1]`, K=3 gives 0 (wraps 5,6,0); `[0,1,0,1,0]`, K=3 gives 1; `[0,0,0,0]`, K=2 gives 2; `[1,0,1]`, K=3 gives 1.
- Method: first window `0..K-1`, then N-1 slides with `leaving=(i-1)`, `entering=(i+K-1) % N`; exactly N windows; when K = N nothing special is needed.
- Known pitfalls: sizing a wrapped window from `l` and `r` (size ambiguity when K = N); stopping after fewer than N windows; reading out of bounds when `l` reaches n.
- Related LeetCode problem for practice: 2134 (circular, grouping 1s).

### B5. Paste fixtures
Create at least five fixtures in `/tests/fixtures/paste/`: a fully labelled paste (B2 with code), a statement-only paste (B3), a free paste with no labels (B1 with code), a bulk paste with 3 delimited problems, and a malformed paste (missing code fence, unknown pattern name) that must land in the confirm screen as "unmatched" without crashing.

---

## Appendix C. Coverage-audit report format

```
Coverage audit 2026-12-16T10:00Z
LeetCode tags: 71 fetched, 71 mapped, 0 unmapped
Codeforces tags: 38 fetched, 38 mapped, 0 unmapped
CSES sections: 12 seen, 12 mapped
cp-algorithms sections: 17 seen, 17 mapped; articles 143 seen, 141 mapped, 2 unmapped
NeetCode categories: 18/18 mapped
Striver steps: 18/18 mapped (structure verified on 2026-12-16)
Pattern lists (Grokking/AlgoMaster/Sean Prashad): 24/24 names mapped
Nodes missing fields: 0 | Nodes with < 3 canonical problems: 12 (list) | Nodes without a trap: 3 (list)
Unmapped inbox: 2 open items
```

(The numbers above are an example of the output shape only; the real run must compute them.)

---

## Appendix D. Definition of done for version 1

- The user can open any pattern, copy a prompt, paste back 10 problems, solve them, and log each with a recognition time and a confirmed sub-pattern.
- The daily card shows a Pattern of the Day, a DSA problem and a Surprise tile; the Surprise reveals a previously solved problem without its pattern label, collects a guess, and updates confidence and the next review.
- Saturday produces 5 revision targets and a prompt.
- Sheets show progress and feed pattern progress.
- The coverage audit runs and reports honestly.
- Everything exports to JSON and Markdown.
- The user has used the app for two weeks without friction.

---

## Review additions for implementation

My main input is to **measure cold recognition separately from guided practice**. If I open “Sliding Window” and solve a problem from its ladder, the app has already told me which pattern to use. If I re-solve yesterday’s problem in Surprise, I may remember it. Both are worth tracking, but the eight-week goal specifically asks whether I can recognize an **unseen** problem within two minutes. Add a blind first-attempt mode that hides the label, records my first guess and time, then lets me confirm the actual pattern after solving. Report the result as “correct within two minutes on X of Y unseen medium problems.”

From a read-through, I’d also tighten these parts before implementation:

| Area | Suggested change |
|---|---|
| **B1 · Hill Emergency Posts** | Clip each interval to `[0, N−1]` before bucketing right endpoints. For an uncovered interval `[L,R]`, the rightmost valley at or before `R` must also be at least `L`. Define a single hill point as a valley so `h=[7], d=[0]` has an unambiguous answer of `1`. |
| **B2 · Spike Control** | State that readings are non-negative. The shrinking-window solution depends on it. With `[15,-1]`, the entire period is valid, but a window that discarded `15` can never recover it. |
| **B3/B4 · Window fixtures** | B3 already tests the tricky frequency transitions well. For B4, specify `1 ≤ K ≤ N` and add `s=[0], K=1 → 1` to cover a one-lamp circle. |
| **B5 · Paste fixtures** | Give each sample an expected draft. For the malformed paste, assert that the code survives the missing fence, the unknown label stays unmatched, and parsing creates zero attempts. This catches silent data loss even when the screen renders successfully. |
| **Appendix C · Coverage** | Show the last successful fetch date and whether each source used a live response or a cached snapshot. A failed fetch with an empty result must never produce a green “0 unmapped.” Also report taxonomy completeness separately from external-tag coverage. |
| **Appendix D · Acceptance** | Repair the truncated audit/export bullet. Make “two weeks without friction” measurable using the existing 30-second goal. Measure paste-to-confirm time across those two weeks and verify that a JSON export restores the same attempts, code, and review dates. |

The Phase 3 scheduling acceptance test uses a first solve on January 1 followed by a first review on January 4. An unaided pass on January 4 schedules the next review for January 11.
