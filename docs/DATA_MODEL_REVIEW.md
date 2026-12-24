# Data-model review

**Date** 2026-12-17  
**Status** Proposed revisions to PLAN.md §14 before Phase 1 migrations.

| Area | Proposed storage and invariant |
|---|---|
| Ownership and identity | Create a single owner profile with a UUID. Create entity UUIDs on Android at write time. Keep globally shared `catalogue_problems` separate from owner-scoped `problems`, which may reference a shared record. Imported platform identity is unique by `(source, source_id)` in the shared table. Owner-linked catalogue copies are unique by `(owner_id, catalogue_id)`. If a verified source ID is unavailable, allow nullable metadata and present title/statement matches as suggestions. |
| Statements and provenance | Catalogue rows contain only metadata from a recorded source. Private rows hold pasted or generated text. Record origin, source evidence, and retrieval/version metadata. A local problem references a stable ID across attempts and can appear in multiple sheets. Future sheet definitions are shared when bundled and owner-scoped when custom. Attempts, notes, mutations, and overrides inherit or enforce owner scope. |
| Taxonomy | Store nodes with stable IDs, unique slugs, hierarchy, lifecycle and ordering. Keep prerequisite edges, aliases, confusable pairs, external mappings, and canonical example links as data. Validate unknown parents, kind/parent compatibility, duplicate IDs, prerequisite cycles, cross-reference targets, and allowed fields. Legacy attempts may reference retired nodes. Apply seed updates transactionally by ID and retain owner edits as overlays. |
| Classification | Allow a problem to remain unresolved in an import inbox. A confirmed labelled object has one primary sub-pattern and distinct secondaries. Store confirmed attempt labels so a future problem relabel preserves historical observations. Keep suggestions and provenance separate from confirmed rows. |
| Ladder and generation | Introduce `generation_requests`, `ladder_sets` and `ladder_slots`. Use `(set_id, slot_index)` as the slot key, with a unique import key for each request/ordinal. Allow multiple sets per node. Store the targeted node separately from the eventual solution classification so L4 can resolve to another pattern. A slot links to one problem; that problem can have many attempts. Use stable batch and slot references plus the app-assigned problem UUID. |
| Attempt and recognition | Separate immutable original paste from editable confirmed fields. Store elapsed recognition seconds, solve seconds, practice context, first guess, when labels/hints were seen, and recognition mode. Keep timestamps in UTC and record local day/time zone for reporting. Retain attempt revisions and correction timestamps. Hidden guesses, guided solves, and re-solves are separate populations. |
| Idempotency and sync | Each write has a persistent operation UUID. Store the problem, attempt, mistakes, and queued mutation in one local transaction when sync is enabled. On the API, key receipts by owner and operation UUID and reject reuse with changed content. A future pull cursor and tombstones preserve updates and deletions across devices. Concurrent edits use revisions and explicit conflict handling. |
| Derived records and exports | Give card items and review events unique business keys. Recompute mastery and streaks from dated records. Persist the goal and timezone rules used at the time of each card. Include stable IDs, raw pastes, provenance, timestamps and a schema version in JSON. Validate a full restore transaction before committing. Exclude provider keys and transient sync credentials. |

## Flow trace

1. An imported sheet references catalogue problem P. A solve creates one private record for P and attempt A. Both sheets referencing P pick up the same solved state.
2. A generated ladder slot has its own Problem Q. The generated return-log header includes the set/slot reference. The app resolves that reference to Q and locks its identity during confirmation. A repeated log creates attempt B2 for Q, while retrying the same save returns B1.
3. A blind attempt records the first guess and label exposure before submission. A guided attempt counts toward practice progress. A Surprise uses an already solved problem and contributes re-solve data. Only eligible blind first reads enter the unseen recognition metric, with the threshold at 120 seconds and a separate incomplete-guess count.
4. Editing a result creates a revision against the same attempt. Current computed progress reflects the edit. The original paste and already-published report snapshots retain their recorded history.
5. Restoring a backup preserves Q and both attempts, along with their raw text, notes, and timestamps. Repeat import is deduplicated by ID. Sheet, Daily Card, Surprise and review records enter this round trip when their phases ship.

## Decisions to verify in implementation

- Add foreign-key and uniqueness tests to both schemas. Enforce at most one primary with a database constraint or index and require a primary at the confirm boundary. Add coverage invariants and per-user history indexes.
- Prefer explicit UTC instants plus local date fields over inferring past local days from the current timezone. Lock in first solve +3 days and first successful review +7 days in Phase 3 tests.
- Give a failed import an error receipt while rolling back domain writes. Keep raw original user text private. Store a hash and usage counts for LLM calls. Hosted Generation 10 needs only taxonomy inputs, so it should omit solution code and notes.
