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

# Round 4
- AndroidManifest.xml: USE_EXACT_ALARM (exact alarms auto-granted)
- MainActivity.kt: playSound supports custom URI
- notification_service.dart: alarm-clock mode for intervals <= 15 min, previewSound, reminderHealth
- reminders_view.dart: "সাউন্ড টেস্ট" plays the chosen sound; separate notification test; status card with one-tap fixes
- planner_vm.dart: previewSound / reminderHealth

# Round 5 - reminders rebuilt (root-cause fix)
Old design pre-registered up to 150 alarms starting from the beginning of the day, so with 3 reminders
everything after ~09:00 was never scheduled. Now each reminder has ONE native self-chaining exact alarm.
- NEW android/.../ReminderScheduler.kt, ReminderReceiver.kt
- AndroidManifest.xml (receiver), MainActivity.kt (setReminders/clearReminders/getReminderStatus)
- notification_service.dart: zikr removed from plugin plan; _syncNativeReminders; health uses native status
- reminders_view.dart: status card shows next reminder time
