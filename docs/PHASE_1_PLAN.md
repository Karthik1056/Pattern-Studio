# Phase 1 implementation plan

**Date** 2026-12-17  
**Gate** Owner approval of the Phase 0 package.

The original stack choices in this breakdown predate the local-first V1 revision. [Current V1 decisions](../PLAN.md#current-v1-decisions) and [acceptance runbook](V1_ACCEPTANCE.md) apply to the implementation.

| Order | Work | Pass condition |
|---|---|---|
| 1 | Bootstrap Flutter Android, Node.js/TypeScript Fastify, Drift, Prisma/Postgres, test tooling and layout. Lock dependencies and document emulator setup. | Android debug build and API health check work. Both databases migrate from empty; Android migration fixtures cover existing data. CI runs lint and tests. |
| 2 | Encode D0–D9, glossary fields, recognition signals, mappings, prerequisites and confusable pairs in versioned seeds. Add validators, bundled seeding, a catalogue editor with stable IDs, and a CI command for Phase 1 structural coverage. | Invalid parents, duplicate IDs, cycles and missing explanations for sparse canonical coverage fail. Phase 1 report shows pending source coverage explicitly. The first launch loads offline and seeding twice is idempotent. |
| 3 | Build the Pattern Library and Studio with search, status, recognition timer, attempt timeline and ladder. Resolve cross-reference-only entries through explicit links or meaningful sub-patterns reviewed during seed conversion. | From the Library, reach every enabled sub-pattern in at most three taps. Verify search latency under 200 ms on the full catalogue and representative device. Status rules are documented and unit tested. |
| 4 | Implement the labelled/free/bulk parser, data-driven candidate ranking, durable draft, and confirmation. Store raw paste, attempts, mistakes, and problem links in one transaction. Add undo and duplicate handling. | Port Appendix B fixtures plus malformed fences, unknown labels and retries to Dart tests. Unknown labels stay unmatched. Saving twice with one operation ID creates one attempt. Existing generated problems retain their IDs on re-attempt. |
| 5 | Ship copyable T1–T8 prompts. Offer `Generate 10` through the authenticated hosted model adapter and `Copy prompt` through any external assistant. Both use the same validated import preview and offline repository. | A full batch maps to L1, L1, L2, L2, L2, L3, L3, L4, L5, TIMED. A three-block batch works with explicit partial import. On a 429, busy response, or timeout, held state survives and the copy route remains usable. |
| 6 | Add versioned JSON export/restore and Markdown export through Android storage sharing. Write run instructions and taxonomy extension steps. | Export, restore into an empty local DB, and compare IDs, attempts, raw pastes, code, mistakes, and ladder positions. Verify export offline. |
| 7 | Validate the end-to-end release on Android. | Open Sliding Window → Multi-constraint window → generate or paste a set → log one solve → close app → reopen in airplane mode → verify attempt and export. Time the user's paste-to-save interaction against the 30-second goal and report the measured device and sample. |

## Generated problem and return-log contract

- Request a batch for a specific taxonomy revision and sub-pattern. Each entry supplies `slot_index`, `title`, `statement`, input/output format, constraints, and one worked input/output example without solution steps. Phase 1 import also accepts the plan's delimited text. Validate indices and required fields, present rejected blocks, and preserve valid entries on retry without overwriting existing practice.
- Every stored problem offers **Copy log template**. The app pre-fills its stable problem ID and title, while keeping user fields empty so the learner can record the actual attempt. In the external AI prompt, ask for one return-log template per problem using the batch reference and ordinal. During import the app links the template to the real problem ID. Hide the answer label on trap prompts. Record actual classifications in confirmation.

```text
PROBLEM_ID: <filled by app after import>
TITLE: <filled from saved problem>
RECOGNITION:
TIME:
RESULT:
HINTS:
CONFIDENCE:
LANGUAGE:
CODE:
NOTES:
```

- For Gemini, start with the free-tier model available in the owner's project. Validate ten generated entries and example consistency on a live smoke test when a backend key is configured. Use structured output, a timeout, bounded retries, and a quota budget. Verify the fallback with a deterministic provider stub even when the live provider is unavailable.

## Later milestones

Sheets, Daily Card, and Surprise remain Phase 2. Reviews and reminders remain Phase 3. Analytics and reports remain Phase 4. Provider sync, full external coverage, and optional AI classification remain Phase 5. The Cloud practice sync milestone needs an implementation scope and hosting decision before rollout. Phase 1 delivers durable offline practice and JSON backup.
