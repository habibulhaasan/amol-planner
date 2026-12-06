# Round 2 changes
Copy over the project at the same paths, then `flutter clean && flutter pub get && flutter build apk --release`.
UNINSTALL the old app first (clears the stale scheduled-notification store that was crashing it).

- android/app/build.gradle.kts, android/app/proguard-rules.pro  -> crash fix
- lib/main.dart                                                  -> crash-proof startup
- lib/ui/features/tracker/habit_detail_sheet.dart                -> current month, edit reminder time, stats fix

Plus all files from round 1 (notification_service, notification_actions, manifest, MainActivity, repository, vm, settings_view).

# Round 3 (reminders)
- lib/domain/models.dart, constants.dart            -> custom sound + start time fields
- lib/data/services/notification_service.dart       -> new v3 channels (heads-up, per-sound), custom sound, start-time anchor, real test notification
- lib/ui/core/planner_vm.dart                       -> plumbing
- lib/ui/features/reminders/reminders_view.dart     -> "pick sound from storage", "first reminder time", "test now"
- android/.../MainActivity.kt                       -> importSound (MediaStore)
