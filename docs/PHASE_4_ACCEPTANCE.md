# Phase 4 acceptance

## Metric definitions

| Metric | Calculation and sample |
| --- | --- |
| Strength | Use the last 90 days with weights of `0.5^(age/30)`. Multiply the weighted unaided solve share, confidence divided by five, and share of times at or below 120 seconds by 0.35, 0.25, and 0.25, respectively. Multiply their sum by `min(attempts/6, 1)` and add `0.15 × exp(-daysSinceLastAttempt/45)`. Missing confidence and time are excluded from their denominators. The sample is the recent attempt count. Parent scores average practiced sub-patterns using weight `1/tier`. |
| Recognition trend | Median recorded seconds by local calendar week, sub-pattern, and practice mode. Entries without a time are excluded. |
| Blind recognition | Count first attempts on distinct, unseen problems with medium difficulty, a recorded first-guess time, and a confirmed pattern. A guess that matches the confirmed pattern at or below 120 seconds is correct. A timed “I don’t know” counts as incorrect. Skipped and unfinished sessions are excluded. The app excludes exposures it recorded, and you can skip previously seen problems from outside the app. |
| Guess accuracy and confusion | Accuracy is correct drill and Surprise guesses divided by recorded guesses per actual pattern. The matrix groups actual and guessed pattern IDs. Drills contribute the main selection and explicit guesses on other choices. Surprise contributes recorded guesses. Confirmed model suggestions contribute to the matrix when the attempt stores that provenance. |
| Relapse | Needed-solution or abandoned reviews divided by all subsequent logged outcomes after an earlier unaided solve of the same problem. |
| Time per problem | Median known positive solve duration in minutes, grouped by sub-pattern and difficulty. Zero-duration legacy rows and missing times are excluded. |
| Practice habits | Brute-first share among attempts with a recorded flag, and mean hint level among attempts with a recorded level. CSV includes both denominators. |
| Mistakes | Count recorded mistake entries by category and sub-pattern. The sample is the number of attempts in that group. Weekly reports rank categories across patterns and show the latest example recorded in each category that week. |
| Coverage and sheets | Coverage counts active sub-patterns with a solved attempt divided by active sub-patterns per domain. Sheet progress counts solved memberships divided by memberships per sheet, section, or topic. Source IDs and URLs link local copies of the same problem. |
| Staleness | Order scored sub-patterns above 40% by days since the last attempt. |
| Activity and volume | The heatmap counts attempts per local date. Weekly volume counts distinct problems solved, active dates, and how many solved problems were new or previously solved. A problem first solved and repeated in the same period counts once as new. |

Sample warnings appear below five observations. The score on a node with no attempts is empty and the UI displays **Not started**.

## Recompute and export

From `apps/mobile`, use a JSON backup exported from Settings. The date is the end of the local day for analytics. The report date must be a Sunday.

```powershell
dart tool/recompute_analytics.dart BACKUP.json 2027-01-10
dart tool/recompute_analytics.dart BACKUP.json 2027-01-10 --csv recognition
dart tool/recompute_analytics.dart BACKUP.json 2027-01-10 --report 2027-01-10
dart tool/recompute_analytics.dart BACKUP.json 2027-01-10 --markdown 2027-01-10
```

Saved reports are included in backups. Recomputing uses the current attempt labels, taxonomy, sheet memberships, and active sheet. The report snapshot preserves the original values and prose. Reports cover the seven complete days ending Saturday and become available at 08:00 on Sunday local time. Generation happens while the app is active or on the next launch or resume. Reports are available in the app and through local file export.

## Verification

Run `flutter test` from `apps/mobile`. Phase 4 tests cover backup reproducibility, shared problem identities, sample sizes, a Sunday cutoff, frozen reports after edits, blind recognition timing, and CSV and report exports.

The development run passed 31 Flutter tests on the installed test engine and five paste fixtures. The command-line recompute produced matching results in CSV, JSON, and Markdown from a sample backup.

On Android, log a timed blind attempt in airplane mode. Open its Analytics breakdown, export a CSV through the file picker, and reopen the app to check the data. Open the weekly report, export JSON and Markdown, then restore a backup and compare the saved report. The APK build is pending because Flutter received a Windows access error when starting its Java version check. ADB reported no connected device.
