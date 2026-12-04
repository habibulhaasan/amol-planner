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
    const android = AndroidInitializationSettings('@mipmap/ic_launcher');
    const settings = InitializationSettings(android: android);
    await _plugin.initialize(settings);
    _initialized = true;
  }

  Future<bool> requestPermission() async {
    await init();
    final androidImpl = _plugin.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();
    final granted = await androidImpl?.requestNotificationsPermission();
    return granted ?? true;
  }

  Future<void> syncScheduledTasks({
    required bool enabled,
    required Map<String, CalState> calendar,
  }) async {
    await init();
    await _plugin.cancelAll();
    if (!enabled) return;

    final now = DateTime.now();
    const details = NotificationDetails(
      android: AndroidNotificationDetails(
        'amol_calendar_tasks',
        'ক্যালেন্ডার কাজের রিমাইন্ডার',
        channelDescription: 'নির্ধারিত সময়ে ক্যালেন্ডার কাজের নোটিফিকেশন',
        importance: Importance.high,
        priority: Priority.high,
      ),
    );

    var notifId = 100;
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
              'ক্যালেন্ডারের কাজ',
              task.t,
              tz.TZDateTime.from(scheduled, tz.local),
              details,
              androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
              uiLocalNotificationDateInterpretation:
                  UILocalNotificationDateInterpretation.absoluteTime,
            );
          } catch (_) {
            // Ignore scheduling errors on restricted devices
          }
          if (notifId > 160) return;
        }
      }
    }
  }
}
