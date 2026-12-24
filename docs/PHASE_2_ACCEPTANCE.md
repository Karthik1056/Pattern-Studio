# Phase 2 acceptance

## Automated checks

Run `python scripts/seed_sheets.py --check` from the project root, then `flutter test` from `apps/mobile`.

The tests cover stable card selection after backup restore, one skip per day, tomorrow’s skipped item, grace-window scoring, weekly freezes, shared sheet progress, and idempotent imports. They also cover seed reproducibility, Surprise modes and cooldowns, the public reveal payload, and recognition drill choices and submission.

The development run passed 14 Flutter unit and widget tests and five independent paste fixture scenarios. The Flutter tests ran directly on the installed Flutter test engine because the Flutter command failed during Android Studio discovery.

## Android walkthrough

1. Launch the app in airplane mode. Open **Today** and verify its three tasks. Reopen the app and confirm the pattern and sheet item remain the same.
2. Open **Sheets** and log a shared problem from NeetCode 150. Confirm that Blind 75 reflects the same solve. Import a small CSV twice and compare the item counts.
3. Return to Today and skip Slot B. Confirm a different problem is offered if one is available. Set an active sheet, goal and grace preference before the next day’s card.
4. Use practice history with a solved attempt at least three days old. Open Surprise, record a guess and submit. Confirm the pattern, old code and old notes appear after submission. Repeat with Hard mode and verify the countdown.
5. Export JSON, restore it in a fresh local installation, and compare the card, sheet membership, Surprise outcome and attempt history.

The APK build is unverified. Flutter received a Windows access error during its Java version check, the offline Gradle retry stopped before Android compilation, and ADB listed no connected device. Review scheduling and reminders are Phase 3. Phase 2 stores your Surprise guess, elapsed time, hint level and outcome on the linked attempt for later review scheduling and reporting.
