# Notification / reminder fixes

Not compiled here (no Flutter SDK in my sandbox): run `flutter pub get && flutter analyze && flutter test`.
No new packages needed.

Files (copy over your project, same paths):
- android/app/src/main/AndroidManifest.xml
- android/app/src/main/kotlin/com/amolplanner/hasan/MainActivity.kt
- lib/data/services/notification_actions.dart   (NEW)
- lib/data/services/notification_service.dart
- lib/data/repositories/planner_repository.dart
- lib/ui/core/planner_vm.dart
- lib/ui/features/settings/settings_view.dart
