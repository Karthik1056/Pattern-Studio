# Phase 3 acceptance

## Automated checks

Run `flutter test` from `apps/mobile`. The Phase 3 tests cover the three-day first interval, the seven-day first unaided review, partial and failed outcomes, maximum intervals, due reviews after backup and edits, the Surprise weight boost, five distinct weekly targets, the two-per-domain cap, revision imports, duplicate submissions, and one week of carryover. Widget tests open Due Today and a weekly session from Today.

The development run passed 27 Flutter tests on the installed test engine and five Dart paste fixtures. The Android Kotlin sources compiled against the installed Android SDK and Flutter embedding.

## Android walkthrough

1. Save a solved attempt. On the third local day, reopen the app in airplane mode and check **Today → Due today**. Log an unaided solve with confidence 3 or higher and confirm the review returns seven days later. Export and restore a backup and compare the queue and saved attempts.
2. Set the revision day to the current weekday and open **Today → Weekly revision**. Confirm that the five targets are distinct. Reopen the app and confirm the same targets are assigned. Open a resurfaced problem, or copy a fresh prompt and paste a title and statement. Save a solution or failure and verify the session summary. A session with logged progress stays open through the following calendar week. A session with zero logged targets closes at the end of its scheduled week.
3. Enable Android reminders and grant notification permission. Set a reminder several minutes ahead with quiet hours clear. With the app in the background, check the notification, then verify that subsequent reminders that day are suppressed. On another day, finish the Daily Card before its evening reminder and check for suppression. Verify quiet hours, permission denial, and rescheduling after a reboot. Matching quiet-hour start and end times disables quiet hours.

Reminders use inexact Android alarms, which can arrive later under battery restrictions. On the configured revision day the revision reminder takes priority over the optional morning reminder. [Android alarm scheduling](https://developer.android.com/develop/background-work/services/alarms)

The APK and Android walkthrough remain pending. Flutter encountered a Windows access error when starting its Java version check, the offline Gradle retry exited before packaging, and ADB listed no connected device.
