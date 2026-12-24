# V1 acceptance

## Android device

1. Build and install the debug APK with `flutter run` from `apps/mobile`. Start and log three distinct attempts with code, notes, and recognition duration. Record each title and duration for comparison.
2. Turn on airplane mode and force-stop the app. Reopen it. Confirm that all three attempts still have the same titles, code, notes, label, and recognition duration. Open a stored problem and export JSON while offline.
3. Time ten paste-to-save flows on this device. Start when pasting the prepared input, and stop when the save succeeds. Time manual confirmation along with parsing. Use a mix of labelled, free-form, repeated-problem, and malformed pastes. Record all ten times and report the median. The target is under 30 seconds.

The debug APK built and installed cleanly outside the Codex Windows sandbox onto Samsung `SM_S721B` (`RZCY805LXFW`, Android 17). The earlier build failure was caused by Codex sandbox restrictions on launching the Android Studio JDK and writing lock files to the user `.android` directory.

Verified on `SM_S721B` (`2026-12-22`):

- **Three distinct attempts & offline persistence**: Logged `Spike Control` (`240s`, `Multi-constraint window`), `Pair Target` (`120s`, `Complement lookup`), and `Window Budget` (`180s`, `Frequency map / counting`) with code and notes. Enabled airplane mode, force-stopped `dev.karthik.pattern_studio`, reopened the app, verified all three attempts and their saved fields in `Practice history`, and exported JSON backups (`/sdcard/Download/pattern-studio.json`, `/sdcard/Download/pattern-studio (1).json`) while offline.
- **Ten timed paste-to-save runs**:
  - `labelled_1`: `11.54s`
  - `labelled_2`: `11.53s`
  - `labelled_3`: `15.24s`
  - `free_1`: `15.55s`
  - `free_2`: `15.32s`
  - `free_3`: `16.30s`
  - `repeat_1`: `14.76s`
  - `repeat_2`: `15.01s`
  - `malformed_1`: `16.08s`
  - `malformed_2`: `15.36s`
  - **Median**: `15.28s` (target `< 30s`).
- **Device walkthroughs**: Verified `Daily Card` (Pattern of the Day, practice ladder, recognition drill guard, DSA Problem of the Day), `Surprise` (`Reveal Surprise` mode picker), `Sheets` (`NeetCode 150`, `Blind 75`, `CSES Problem Set`, `Striver A2Z`), `Reviews` (`Weekly reports` and `Weekly revision day`), `Reminders` (`Daily practice settings` / `Android reminders`), `Analytics` (`Activity heatmap`, `Pattern strength`, `Sheet progress`), and `Source coverage` (`LeetCode references` 74/74 mapped, offline/unfetched sources marked `Unavailable`, `Unmapped inbox` entries).

## Gemini classification benchmark

The [40 labelled original cases](../tests/fixtures/classification/original40.json) include deliberate look-alike cases. Run the validation and export just the problem IDs and statements.

```powershell
python scripts/classification_score.py --prompts classification-input.json
```

For each case send the statement and the same catalogue vocabulary to the chosen model in a fresh context. Ask for one sub-pattern ID or `null`. Keep the answer key and look-alike markers outside the prompt. Write results as an array of records with `id`, `subpattern_id`, and optional `latency_ms`, `input_tokens`, `output_tokens`, and `cost_usd`. Record model ID, prompt version, and cost assumptions with the results. Then run:

```powershell
python scripts/classification_score.py --predictions classification-predictions.json
```

The scorer reports top-1 accuracy, trap accuracy, abstentions, invalid IDs, median latency, and total reported cost. No live Gemini credential was configured for this workspace. Model accuracy and cost remain unmeasured.
