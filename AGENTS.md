# Repository Guidelines

## Project Status and Structure

This workspace contains Pattern Studio, an Android DSA practice tracker backed by a hosted API (`RemotePracticeStorage`). Read [PLAN.md](PLAN.md) for requirements and phase acceptance criteria. See [modelsList.md](modelsList.md) for recommended model assignments and [docs/RESEARCH_NOTES.md](docs/RESEARCH_NOTES.md) for Phase 0 source verification.

## Storage & Backend (Important)

- Pattern Studio **uses the remote backend** (`RemotePracticeStorage` in `apps/mobile/android/app/src/main/kotlin/dev/karthik/pattern_studio/MainActivity.kt` and `PracticeReminders.kt`) talking to `/api/pattern-studio/records` and `/api/pattern-studio/records/commit` (default proxy URL in `apps/mobile/lib/proxy.dart`: `https://cache-money-api.vercel.app`, access token stored with Android Keystore protection).
- **Do NOT replace `RemotePracticeStorage` with local SQLite (`SQLiteOpenHelper`) or remove the backend connection prompt / default URL.**

The Flutter app, repository, parser, selection, and scheduling live in `apps/mobile/`. The backend/generation proxy lives in `apps/api/`. Keep taxonomy seed data in `data/taxonomy/`, sheet seeds in `data/sheets/`, and fixtures in `tests/fixtures/`.

## Build and Development

Use [README.md](README.md) for local setup, Android builds, tests, seed generation, and coverage checks.

## Coding and Data Conventions

Follow the formatter and linter configured for the chosen stack. Use descriptive names and preserve stable taxonomy IDs such as `ARR.SW.3` across renames. Define patterns, recognition signals, and external mappings in seed data. Inject time and randomness into scheduling and selection logic so results can be tested. Preserve raw pastes, require confirmation before saving suggested labels, and leave unverified third-party metadata fields empty. Keep provider keys out of browser code and keep external integrations optional.

## Testing and Review

Use the phase acceptance criteria in `PLAN.md` to verify each change. Cover malformed and bulk paste with fixtures, review dates with table-driven cases, and stable daily selection with a fixed seed. Check that Surprise responses withhold pattern labels before submission and that the coverage audit reports unavailable or stale source data. Use Flutter widget tests for key Android UI flows and record device acceptance separately.

## Commits and Pull Requests

The workspace has no Git history yet. Once version control is initialized, use short, imperative commit subjects. In pull requests, describe the behavior change, list verification performed, and link related issues when available. Include screenshots for visible UI changes.
