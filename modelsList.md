# Model recommendations for DSA Pattern Mastery

Use **Sol for everyday development**, **Astra for design decisions and high-impact reviews**, and **Luna for bounded extraction and formatting**. The daily practice loop can run offline with deterministic code. These assignments are recommendations for [PLAN.md](PLAN.md) and await project-specific benchmarking. [OpenAI model-selection guide](https://developers.openai.com/api/docs/guides/model-selection)

## Development by phase

| Phase | Astra | Sol and Luna |
|---|---|---|
| **0 · Research and architecture** | Resolve specification conflicts and review the data model. Define how shared problems coexist with private statements, how edits affect metrics, and what source evidence qualifies for a seed. | **Sol** checks live APIs, terms, licenses and response fields, records failed checks, and drafts the architecture decision. **Luna** extracts fields from fetched responses and formats the evidence log. |
| **1 · Library, Studio and Logger** | Review taxonomy cross-references, primary and secondary labels, trap classification, and malformed pastes where a plausible guess could become a wrong label. | **Sol** builds seed validation and loading, the admin editor, library, ladder, prompts, offline parser, confirmation flow, attempts, and exports. **Luna** converts reviewed rows to JSON and formats fixtures. |
| **2 · Sheets, Daily Card and Surprise** | Design blind recognition and review API responses, URLs, and screens for clues. Distinguish unseen guesses, guesses after hints, and re-solves. | **Sol** builds sheet imports, shared progress, daily selection, weighted sampling, timers, guesses, and reveal screens. Test card stability, empty pools, cooldowns, and hidden labels. **Luna** normalizes verified sheet metadata. |
| **3 · Reviews, revision and reminders** | Settle first-solve and first-review intervals, partial success and failure, midnight grace, weekly freezes, and revision carryover. | **Sol** builds the scheduler, due list, five-target revision, notifications, and settings. **Luna** turns agreed scenarios into table-driven test cases. |
| **4 · Analytics and weekly reports** | Define the denominator for recognition within two minutes, treatment of missing times, and reproduction of historic reports after edits. | **Sol** implements strength, confusion, relapse, trends, heatmaps, CSV, and reports. **Luna** can draft optional prose from computed facts. SQL and tested functions produce the metrics. |
| **5 · External sync and coverage** | Review ambiguous mappings and define how stale snapshots, partial fetches, ignored tags, and disputed canonical examples affect coverage. | **Sol** builds adapters, throttling, replay, the unmapped inbox, CI, and optional LLM integration. **Luna** proposes mappings for review. The audit computes counts from snapshots and mappings. |

Before Phase 1, use Astra to trace a problem through sheet import, a guided solve, a blind attempt, a Surprise re-solve, an edit, and a backup restore. Specify which records change and which metrics count each attempt.

## Model calls inside the app

| Task | Recommendation |
|---|---|
| Labelled pastes, durations, code fences, known aliases and prompt filling | Deterministic code so the same paste reproduces the same draft. |
| Optional unlabelled paste classification (T9) | Try **Luna** or **Claude Haiku** with a shortlist of valid IDs and an `unmapped` option. The learner confirms the result. [Anthropic Haiku overview](https://platform.claude.com/docs/en/models/haiku-5-5/overview) |
| Ordinary practice problems, hints, extra tests, code feedback and explanations (T1–T8) | Use **Sol** or **Claude Sonnet** if generation is integrated. The app can also render copyable prompts. [Anthropic model overview](https://platform.claude.com/docs/en/models/overview) |
| Difficult traps, combined-pattern problems, and disputed solutions | Use **Astra on demand**, especially for L4 and L5. Ask for a counterexample to the tempting approach and an independent check of the expected answer. |
| Daily Card, Surprise weights, review dates, streaks, reminders, dashboards, coverage and backups | Use deterministic code. Inject the date and random seed in tests. Render weekly reports from computed metrics with optional model-written prose. |

For the first release, use **Astra for Phase 0 review**, **Sol to build Phase 1**, and **heuristics for the logger**. Before enabling paid classification, compare heuristics and a small model on the same confirmed pastes. Measure first-suggestion accuracy, wrong suggestions on unknown patterns, median time to confirm, and cost per confirmed save. Use Appendix B for parser edge cases and include unlabelled examples from several taxonomy domains.
