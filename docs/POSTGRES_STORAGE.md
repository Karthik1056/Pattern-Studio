# PostgreSQL app storage

The Android app now requires a network connection and the Cache Money API. Every app collection uses `/api/pattern-studio/records`: pasted problems, code, attempts, sheets, custom patterns, drafts, daily cards, recognition drills, revisions, reports, preferences, and prompt edits. SQLite is no longer opened or written. Runtime collections are held in memory after loading from PostgreSQL.

The app defaults to `https://cache-money-api.vercel.app`. The updated backend requires an account session for practice data. Provider API keys and PostgreSQL credentials stay on the server. See [account setup and rollout](ACCOUNTS.md).

Full mobile records are stored through Prisma in `pattern_studio.mobile_records` as JSONB keyed by owner, collection and ID. `mobile_state` tracks the owner's revision. These are the authoritative mobile records; the older typed endpoints retain their own records and are not a second synchronization path. A commit writes multiple collections atomically and checks the revision to reject stale devices. Reopen the app after a revision conflict or an ambiguous network failure. The app applies a change to memory only after the backend acknowledges it.

The Gemini generator uses `/api/pattern-studio/generate`. Its generated questions are saved in the typed generation tables and imported into the mobile collections for ladder practice. Pasted external AI output uses the same remote collection commits as every other app write.

## Existing data and deployment

Export an existing app installation's JSON backup before updating, then restore it in the connected app. Existing database files are left untouched and are never used by the updated app. There is no automatic SQLite migration.

Apply the new `20261222_mobile_storage` migration, deploy the backend, and configure `GEMINI_API_KEY`, `DATABASE_URL`, and `DIRECT_URL` on Vercel. Install the rebuilt Android app. Without the deployed storage routes, startup shows connection settings and retry controls.

The legacy deployment used a shared owner. Back up that installation before rolling out accounts. Background reminders use the active Android session and require connectivity. Optional classification and coverage services still require their own supported endpoints.

## Startup and appearance

The app uses light mode only and has no theme selector. Existing dark preferences from older backups do not change the appearance. Startup uses larger pages bounded by response size, saves only missing or changed catalogue entries, and queues reminders after the initial load. Reminder reads filter by collection and record instead of downloading the entire database. No disk cache or SQLite is introduced.

## Verification

The migration is applied and the backend is deployed at `https://cache-money-api.vercel.app` (commit `974e859`). Live API tests verified authentication, round trips for ten pasted problems and their code attempts, large draft payloads, pagination, atomic deletion, invalid collection rejection, and stale-revision conflicts. Test data was removed. Backend production build and Android debug APK build passed. All 45 Flutter tests passed after correcting two test taps to wait for scrolling. Dart analysis reports lint warnings and notices, with no errors. Installation and interactive acceptance on a device remain separate from these build and API checks.
