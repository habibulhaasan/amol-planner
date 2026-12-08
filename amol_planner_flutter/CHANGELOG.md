# Changelog

## 1.1.0 (build 2)

### Fixed
- **Offline data loss on restart:** settings, habits and calendar edits made offline were ignored after the
  app was reopened (the app started from defaults, so reminders looked off and every scheduled alarm was
  cancelled). Cached data that still has unsent writes is now loaded correctly.
- **Alarms are never wiped by a failed/slow load:** notifications are re-planned only after the real
  config and calendar are known.
- **Reminders stopped after a few hours:** interval reminders now use native self-chaining exact alarms
  (one pending alarm per reminder) and keep firing with the app closed, offline and after reboot.
- Habit and calendar notifications fire on time; habit notifications have **Mark as done / Not done**
  buttons that work without opening the app (and offline).
- Release-build crash caused by R8 stripping notification classes.
- Sign-out no longer hangs while offline.
- Habit statistics were counted one month late.
- Editing/renaming a reminder no longer silently changes its sound.

### Added
- Pick a reminder sound from device storage; per-reminder start time; sound preview.
- Habit details: current month by default, editable reminder time.
- Reminder health card (permissions, battery optimisation, next reminder) and Settings shortcut to
  battery optimisation.
- All alarms are removed when the user signs out.

### Security / build
- Release signing credentials moved out of source control (`android/key.properties`).
