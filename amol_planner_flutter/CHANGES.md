# Round 2 changes
Copy over the project at the same paths, then `flutter clean && flutter pub get && flutter build apk --release`.
UNINSTALL the old app first (clears the stale scheduled-notification store that was crashing it).

- android/app/build.gradle.kts, android/app/proguard-rules.pro  -> crash fix
- lib/main.dart                                                  -> crash-proof startup
- lib/ui/features/tracker/habit_detail_sheet.dart                -> current month, edit reminder time, stats fix

Plus all files from round 1 (notification_service, notification_actions, manifest, MainActivity, repository, vm, settings_view).
