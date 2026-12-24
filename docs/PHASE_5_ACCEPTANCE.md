# Phase 5 acceptance

## Source sync and audit

The proxy stores title, source ID, HTTPS link, and supported rating or tag data from Codeforces and AtCoder Problems. AtCoder has no topic tags in this dataset. The proxy fetches only enabled sources, caches successful responses for one day, and backs off on errors. A persistent request reservation prevents requests less than two seconds apart. The last good snapshot remains available with a stale status after a failed refresh.

The CLI audit checks the 74 committed LeetCode reference tags, the Codeforces tag inventory when available, the CSES section inventory, and NeetCode categories from the bundled sheet. It reports taxonomy gaps separately. Sources without an independent inventory show unavailable with an empty count. GitHub Actions checks bundled data during repository verification and runs the live audit weekly.

The live December 18 run returned 11,598 Codeforces problems and 38 tags. The audit mapped 37 and listed `*special` as open. AtCoder returned 10,130 problem records. The bundled audit mapped all 74 LeetCode reference tags. [Codeforces API](https://codeforces.com/apiHelp) · [AtCoder Problems API](https://github.com/kenkoooo/AtCoderProblems/blob/master/doc/api.md)

```powershell
cd apps/api
npm test
npm run typecheck
npm run audit -- --refresh --require-fresh --database sources.sqlite
```

The live audit exits unsuccessfully if either feed is unavailable or stale, a LeetCode reference tag is unmapped, or a new unmapped Codeforces tag lacks a tracked entry. Tracked unresolved entries remain visible. Use `--resolutions coverage-decisions.json` to apply exported reviewed decisions to a CLI audit. For a decision using a new local sub-pattern, add the stable ID to the shared catalogue before applying the export to CI.

## Android walkthrough

1. Enable the desired source on the proxy and open **Settings → Source coverage**. Refresh, check counts and timestamps, search for a problem, and save it to Sheets. Repeat the save to verify membership stays unique.
2. Open the unmapped inbox. Map a label to an existing or newly created sub-pattern, or ignore it with a reason. Reopen a saved decision and verify it returns to the inbox. Export and restore a JSON backup to verify decisions survive.
3. Put the device in airplane mode. Open the saved sheet and source coverage. Try refreshing and verify the previous report remains visible and the feed is identified as stale.
4. With Gemini configured, paste an approved practice problem and request a suggestion. Choose whether to include code. Confirm a primary sub-pattern and save. Verify the raw paste and accepted label are intact. In airplane mode, confirm a paste manually. The app keeps a hash of provider responses and the suggested label for review.

The development run passed 36 Flutter tests, 10 proxy tests, and five parser fixtures. The strict audit passed against freshly fetched snapshots. The local proxy smoke test checked authorization, cached metadata search, and disabled AI routes without a Gemini key.

The Android walkthrough and a live Gemini classification call are still pending. Flutter could not start the Windows Java version check, and ADB listed no connected device. Automated Gemini tests used a stub.
