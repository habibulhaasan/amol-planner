import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest_all.dart' as tz;
import 'package:timezone/timezone.dart' as tz;

import '../../domain/models.dart';

class NotificationService {
  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();
  bool _initialized = false;

  Future<void> init() async {
    if (_initialized) return;
    tz.initializeTimeZones();
    _configureLocalTimezone();
    const android = AndroidInitializationSettings('@mipmap/ic_launcher');
    const settings = InitializationSettings(android: android);
    await _plugin.initialize(settings);
    _initialized = true;
  }

  void _configureLocalTimezone() {
    final offsetMs = DateTime.now().timeZoneOffset.inMilliseconds;
    final match = tz.timeZoneDatabase.locations.values.firstWhere(
      (loc) => loc.currentTimeZone.offset == offsetMs,
      orElse: () => tz.UTC,
    );
    tz.setLocalLocation(match);
  }

  Future<bool> areNotificationsEnabled() async {
    await init();
    final androidImpl = _plugin.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();
    return await androidImpl?.areNotificationsEnabled() ?? true;
  }

  Future<bool> requestPermission() async {
    await init();
    final androidImpl = _plugin.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();
    final granted = await androidImpl?.requestNotificationsPermission() ?? true;
    try {
      await androidImpl?.requestExactAlarmsPermission();
    } catch (_) {}
    return granted;
  }

  Future<void> syncScheduledTasks({
    required bool enabled,
    required PlannerConfig config,
    required Map<String, CalState> calendar,
  }) async {
    await init();
    await _plugin.cancelAll();
    if (!enabled) return;

    final hasPerm = await areNotificationsEnabled();
    if (!hasPerm) return;

    final now = DateTime.now();
    const taskDetails = NotificationDetails(
      android: AndroidNotificationDetails(
        'amol_calendar_tasks',
        'Calendar & Habit Reminders',
        channelDescription: 'Scheduled reminders for calendar tasks and habits',
        importance: Importance.high,
        priority: Priority.high,
      ),
    );

    var notifId = 100;

    // 1. Timed Calendar Tasks
    for (final entry in calendar.entries) {
      final parts = entry.key.split('-');
      if (parts.length != 2) continue;
      final y = int.tryParse(parts[0]);
      final m0 = int.tryParse(parts[1]);
      if (y == null || m0 == null) continue;

      for (final dayEntry in entry.value.d.entries) {
        final d = int.tryParse(dayEntry.key);
        if (d == null) continue;
        for (final task in dayEntry.value) {
          if (task.d || task.ntf == false) continue;
          final tm = task.tm;
          if (tm == null || !RegExp(r'^\d{2}:\d{2}$').hasMatch(tm)) continue;
          final tParts = tm.split(':').map(int.parse).toList();
          final scheduled = DateTime(y, m0 + 1, d, tParts[0], tParts[1]);
          if (scheduled.isBefore(now)) continue;

          try {
            await _plugin.zonedSchedule(
              notifId++,
              'Amol Planner · ক্যালেন্ডারের কাজ',
              task.t,
              tz.TZDateTime.from(scheduled, tz.local),
              taskDetails,
              androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
              uiLocalNotificationDateInterpretation:
                  UILocalNotificationDateInterpretation.absoluteTime,
            );
          } catch (_) {}
          if (notifId > 220) return;
        }
      }
    }

    // 2. Category Recurring Reminders
    for (final cat in config.cats) {
      if (cat.ntf != true || cat.tm == null) continue;
      if (!RegExp(r'^\d{2}:\d{2}$').hasMatch(cat.tm!)) continue;
      final tParts = cat.tm!.split(':').map(int.parse).toList();
      var next = DateTime(now.year, now.month, now.day, tParts[0], tParts[1]);
      if (next.isBefore(now)) next = next.add(const Duration(days: 1));
      try {
        await _plugin.zonedSchedule(
          notifId++,
          'Amol Planner · ${cat.n}',
          '${cat.n} ক্যাটাগরির আমলগুলো সম্পন্ন করুন',
          tz.TZDateTime.from(next, tz.local),
          taskDetails,
          androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
          uiLocalNotificationDateInterpretation:
              UILocalNotificationDateInterpretation.absoluteTime,
          matchDateTimeComponents: DateTimeComponents.time,
        );
      } catch (_) {}
    }

    // 3. Individual Habit Recurring Reminders
    for (final cat in config.cats) {
      for (final h in cat.h) {
        if (h.ntf != true || h.tm == null) continue;
        if (!RegExp(r'^\d{2}:\d{2}$').hasMatch(h.tm!)) continue;
        final tParts = h.tm!.split(':').map(int.parse).toList();
        var next = DateTime(now.year, now.month, now.day, tParts[0], tParts[1]);
        if (next.isBefore(now)) next = next.add(const Duration(days: 1));
        try {
          await _plugin.zonedSchedule(
            notifId++,
            'Amol Planner · ${cat.n}',
            h.n,
            tz.TZDateTime.from(next, tz.local),
            taskDetails,
            androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
            uiLocalNotificationDateInterpretation:
                UILocalNotificationDateInterpretation.absoluteTime,
            matchDateTimeComponents: DateTimeComponents.time,
          );
        } catch (_) {}
        if (notifId > 300) return;
      }
    }
  }
}
