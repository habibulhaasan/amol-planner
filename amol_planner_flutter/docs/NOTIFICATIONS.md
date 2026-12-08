# Notifications & reminders - architecture

All alarms are scheduled **locally** so they work offline and with the app closed. Firebase is only a sync
layer; it is never needed to fire an alarm.

| Type | Mechanism | Notes |
|---|---|---|
| Calendar tasks | `flutter_local_notifications` one-shot exact alarms | next 100, earliest first |
| Category reminders | plugin, daily repeating | |
| Habits | plugin: repeating (plain daily/weekly) or next 21 matching days | notification has **Mark done / Not done** actions |
| Interval reminders | native `ReminderScheduler` (Kotlin) | ONE alarm per reminder; on fire it schedules the next slot, then posts the notification |

## Habit action buttons
`notification_actions.dart` -> `notificationTapBackground` (top-level, `@pragma('vm:entry-point')`) runs in a
background isolate and writes `users/{uid}/habits/{year}-{month0}` with `arrayUnion/arrayRemove` on
`c.{habitId}`. The write is queued by Firestore's persistent cache when offline.

## Sync rules (important)
- `PlannerRepository` re-plans alarms only when the real config **and** calendar are loaded.
- Snapshots with `hasPendingWrites` are valid local-cache data and **must** be applied (offline edits from a
  previous session).
- Only an in-flight edit of the current session (`_dirty`) blocks applying a snapshot.
- Sign-out calls `NotificationService.clearAll()` (plugin + native alarms).

## Android requirements
Permissions: `POST_NOTIFICATIONS`, `SCHEDULE_EXACT_ALARM`/`USE_EXACT_ALARM`, `RECEIVE_BOOT_COMPLETED`,
`WAKE_LOCK`, `VIBRATE`. Receivers: plugin `ScheduledNotificationReceiver`, `ScheduledNotificationBootReceiver`,
`ActionBroadcastReceiver`, and `ReminderReceiver` (fire + boot/time/timezone re-arm).
`USE_EXACT_ALARM` is restricted by Google Play to alarm/calendar-type apps; remove it for a Play release if
your app does not qualify (users then grant "Alarms & reminders" themselves; the health card guides them).

## OEM battery management (Samsung, Xiaomi, Oppo, Vivo...)
Set the app to **Unrestricted** battery, remove it from "Sleeping apps", and avoid "Optimize now"/force-stop,
which deletes all alarms until the app is opened again.

## Release signing
Create `android/key.properties` from `key.properties.example`. Rotate any keystore whose password was ever
committed to source control.
