# Pattern Studio

An Android app for DSA pattern recognition, practice ladders, and solution logging. All app data is saved to PostgreSQL through Prisma in the Cache Money API. An internet connection is required. See [PostgreSQL storage and migration](docs/POSTGRES_STORAGE.md) for connection setup and moving existing data.

[Open the web app](https://pattern-studio-lemon.vercel.app).

## Run the Android app

Install Flutter with Dart 3.9 or newer, the Android SDK, and a JDK compatible with the checked-in Gradle wrapper. Connect an Android device or start an emulator.

```powershell
python scripts/seed_mobile.py --check
cd apps/mobile
flutter pub get
flutter run
```

Open **Pattern Library â†’ Arrays â†’ Sliding window â†’ Multi-constraint window**. Use **Copy prompt** to get practice from an external assistant, then **Paste problems** to preview and import the response. Each slot opens the statement, timer, and **Copy log template** action. Pasted problems, code, attempts, and settings are saved to PostgreSQL. Connect the backend before importing or logging.

## Backend setup and Generate 10

Deploy the Cache Money API with the Pattern Studio migrations applied. Configure `DATABASE_URL`, `DIRECT_URL`, and `GEMINI_API_KEY` on the backend. Set the app's public API origin in **Connection settings** or provide `PATTERN_STUDIO_ANDROID_API_URL` when building the APK. See [Pattern Studio accounts](docs/ACCOUNTS.md) for email/password setup and restoring legacy progress.

Generate 10 uses `/api/pattern-studio/generate`; every returned problem includes three explained examples. All other app saves use `/api/pattern-studio/records/commit`. The previous optional `apps/api` proxy is a legacy tool and is not the app's persistence backend. Optional classification and source refresh require their matching services.

## Data and verification

Edit `data/taxonomy/` as the source of truth for shared content. Keep a node's ID when renaming it. Add verified canonical references with source and source ID. Run `python scripts/seed_mobile.py` to rebuild the bundled asset and commit the asset with the edited seeds. The app also supports on-device node edits and new local sub-patterns. Local additions use the copy-prompt route until added to the shared catalogue used by the API.

```powershell
python scripts/seed_mobile.py --check
python scripts/seed_sheets.py --check
python docs/research/phase0_probe.py
python scripts/classification_score.py
cd apps/mobile
dart tool/verify_parser.dart
flutter analyze
flutter test
cd ../api
npm test
npm install
npm run typecheck
```

In **Settings**, export a JSON backup, Markdown grouped by sub-pattern, or a raw attempts CSV. **Export protected backup** adds passphrase protection on Android 8 and later. Restore accepts either JSON backup format and uses the passphrase for a protected file. It merges records by ID and reports conflicts before writing. The appearance setting and default solution language are included in backups.

The Logger saves the current paste to PostgreSQL while you switch screens or close the app. For historical attempts, separate pastes with `=====` on its own line and review each attempt before saving. Use an optional `DATE: YYYY-MM-DD` line to retain the original practice date. The original text is preserved for each attempt. Unknown labels can be reviewed from **Settings â†’ Source coverage**.

## Daily practice and sheets

- **Today** opens one card per local day. Log the assigned practice and sheet problems from their cards. The Pattern of the Day follows the verified catalogue readiness rule. Open the practice ladder to add problems when a selected pattern has no pending slot.
- **Sheets** includes NeetCode 150, Blind 75, 400 CSES tasks and the Striver A2Z topic structure. Select an active sheet from its detail view. Import CSV or JSON through the Android file picker or paste sheet data. See the [sheet provenance](data/sheets/README.md).
- **Surprise** resurfaces a previously solved problem. Record a guess and submit a new attempt to see the saved pattern and compare code. Hard mode uses a 35-minute countdown and disables pattern hints.
- **Settings â†’ Daily practice** sets the goal, grace window, weekly freezes, pattern or topic focus, and the Surprise cooldown. The date and assignments of an existing card are saved in the backup.

A CSV import accepts `sheet,section,subsection,order,title,source,source_id,url,difficulty,tags,pattern_ids`. The `title` column is required. Use an HTTPS URL and the platform ID when available so multiple sheets can share a problem. JSON accepts the same row fields in an array, or an object with an `items` array and a sheet `name`. Separate multiple pattern IDs in a CSV field with `;`. A repeated import skips existing memberships. Open a rowâ€™s overflow button to edit its placement or its primary and secondary patterns. The Striver A2Z sheet includes a CSV template with the bundled section names.

An active sheet and topic use their saved order. When the selected sheet is exhausted, a remaining ladder or local sheet can fill the card. Slot A or B completes with a logged solve, including a solve with hints, and Surprise completes with a submitted outcome. Surprise progress and previous-attempt data stay in the local store. [Phase 2 acceptance checks](docs/PHASE_2_ACCEPTANCE.md)

## Reviews and weekly revision

- In **Today â†’ Due today**, open a solved problem and log another attempt. Reviews start three days after the first solve. Unaided reviews with confidence of at least 3 extend the interval. A failed review is due the next day. Pending reviews also get extra weight in Surprise.
- In **Today â†’ Weekly revision**, open the current weekly session or browse past sessions. A target either resurfaces a saved problem or offers a copyable prompt and a place to paste an original problem. Partial sessions stay open through the following week.
- In **Settings â†’ Daily practice**, choose a revision day and opt into Android reminders. The default reminders are an incomplete Daily Card at 20:00 and weekly revision at 09:00 on Saturday. The morning reminder is optional. Quiet hours default to 22:00â€“07:00, and at most one reminder is delivered per local day.

[Phase 3 acceptance checks](docs/PHASE_3_ACCEPTANCE.md)

## Analytics and weekly reports

- Open **Analytics** from the app bar for pattern strength, the activity heatmap, recognition trends, confusion, sheet progress, and review metrics. Each chart has a CSV export.
- Use **Blind practice** to record a first guess before confirming the solution pattern. The two-minute score counts submitted, timed first attempts on unseen medium problems. Use **Skip problem** if you recognize the problem from earlier practice.
- Open **Weekly reports** in Analytics to read a saved report and export it as JSON or Markdown. A Sunday snapshot covers the previous Sunday through Saturday. The app creates the latest report on or after 08:00 on Sunday while it is open or when you next open it. Recomputing a report previews the current records and keeps the saved copy.

Recompute metrics from a JSON backup with `dart tool/recompute_analytics.dart BACKUP.json YYYY-MM-DD` from `apps/mobile`. [Metric definitions and Phase 4 acceptance](docs/PHASE_4_ACCEPTANCE.md)

## Source coverage and AI label suggestions

In **Settings â†’ Source coverage**, review the bundled LeetCode references, check source freshness, and resolve unmapped labels. When the proxy is connected, use **Refresh sources** and search Codeforces or AtCoder problems to save references to Sheets. Saved references, audit results, and mapping decisions are stored in PostgreSQL.

Set `SYNC_CODEFORCES=true` and/or `SYNC_ATCODER=true` in `apps/api/.env` to opt into source refreshes. A metadata-only proxy needs `APP_TOKEN`. A proxy that also offers generation and AI label suggestions needs `GEMINI_API_KEY`. Connect Android under **Settings â†’ Hosted features**. Use **Settings â†’ Metadata sources** to choose the feeds the app requests and the minimum time between manual refreshes. The Logger sends the fields you choose when you request an AI suggestion, then shows the result for review before saving.

```powershell
cd apps/api
npm run audit
npm run audit -- --refresh --require-fresh --database sources.sqlite
```

The local command audits bundled references or a specified snapshot database. The live command refreshes eligible sources and lists remaining gaps. [Phase 5 acceptance and coverage rules](docs/PHASE_5_ACCEPTANCE.md)

## Phase 1 verification status

- Five Dart parser scenarios and six proxy tests pass in the development workspace. Provider tests use a stub. A direct Flutter-engine smoke test exercised Library â†’ Studio â†’ paste import and an in-memory save/restore.
- The static LeetCode audit maps all 74 reference tags. Eleven Sliding Window sub-patterns meet the daily readiness rule. Editorial gaps are visible in Settings, including the two mixed CSES Additional Problems sections that need task-level mapping.
- An Android device acceptance run, live Gemini generation, and a measured classification baseline and logging median are outstanding. [Acceptance checklist](docs/V1_ACCEPTANCE.md)
