import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest_all.dart' as tz;
import 'package:timezone/timezone.dart' as tz;

import '../../domain/constants.dart';
import '../../domain/models.dart';

class NotificationService {
  static const MethodChannel _audioChannel =
      MethodChannel('com.amolplanner.hasan/audio');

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
        if (notifId > 300) break;
      }
    }

    // 4. Dedicated Zikr / Custom Interval Reminders (24h horizon, inexact for battery efficiency)
    var zikrNotifId = 400;
    final horizon = now.add(const Duration(hours: 24));
    for (final r in config.reminders) {
      if (!r.enabled) continue;
      final details = await _ensureReminderDetails(
        soundId: r.sound,
        audioStream: r.audioStream,
        displayMode: r.displayMode,
      );
      final step = Duration(minutes: r.intervalMin.clamp(5, 720));
      var slot = now.add(step);
      var countForReminder = 0;
      while (slot.isBefore(horizon) &&
          countForReminder < 24 &&
          zikrNotifId <= 520) {
        if (!_isInQuietRange(slot, r.stopFrom, r.stopTo)) {
          try {
            await _plugin.zonedSchedule(
              zikrNotifId++,
              'Amol Planner · ${r.title}',
              'এখন ${r.title}-এর সময় হয়েছে',
              tz.TZDateTime.from(slot, tz.local),
              details,
              androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
              uiLocalNotificationDateInterpretation:
                  UILocalNotificationDateInterpretation.absoluteTime,
            );
            countForReminder++;
          } catch (_) {}
        }
        slot = slot.add(step);
      }
    }
  }

  Future<NotificationDetails> _ensureReminderDetails({
    required String soundId,
    required String audioStream,
    required String displayMode,
  }) async {
    final isPreset = soundId == 'darud_ar' ||
        soundId == 'darud_bn' ||
        soundId == 'darud_swa';
    final isRing = audioStream == 'ring';
    final isPopup = displayMode == 'popup';
    final channelId =
        'amol_zikr_${isPreset ? soundId : 'default'}_${isRing ? 'ring' : 'notif'}_${isPopup ? 'popup' : 'panel'}';
    final channelName =
        'রিমাইন্ডার (${reminderSoundLabel(soundId)} · ${isRing ? 'রিং' : 'নোটিফিকেশন'})';
    final usage = isRing
        ? AudioAttributesUsage.notificationRingtone
        : AudioAttributesUsage.notification;
    final sound = isPreset ? RawResourceAndroidNotificationSound(soundId) : null;
    final importance = isPopup ? Importance.max : Importance.defaultImportance;

    final androidImpl = _plugin.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();
    try {
      await androidImpl?.createNotificationChannel(
        AndroidNotificationChannel(
          channelId,
          channelName,
          description: 'নির্ধারিত বিরতিতে যিকির ও আমলের রিমাইন্ডার',
          importance: importance,
          playSound: true,
          sound: sound,
          audioAttributesUsage: usage,
        ),
      );
    } catch (_) {}

    return NotificationDetails(
      android: AndroidNotificationDetails(
        channelId,
        channelName,
        channelDescription: 'নির্ধারিত বিরতিতে যিকির ও আমলের রিমাইন্ডার',
        importance: importance,
        priority: isPopup ? Priority.max : Priority.defaultPriority,
        playSound: true,
        sound: sound,
        audioAttributesUsage: usage,
        fullScreenIntent: isPopup,
        category: isPopup
            ? AndroidNotificationCategory.alarm
            : AndroidNotificationCategory.reminder,
        visibility: NotificationVisibility.public,
      ),
    );
  }

  Future<void> testReminderNotification({
    required String title,
    required String soundId,
    String audioStream = 'notification',
    String displayMode = 'panel',
  }) async {
    try {
      await _audioChannel.invokeMethod<void>('playSound', {
        'soundId': soundId,
        'audioStream': audioStream,
      });
    } catch (_) {}

    await init();
    final hasPerm = await areNotificationsEnabled();
    if (!hasPerm) return;
    final details = await _ensureReminderDetails(
      soundId: soundId,
      audioStream: audioStream,
      displayMode: displayMode,
    );
    await _plugin.show(
      999,
      'Amol Planner · $title',
      'রিমাইন্ডার টেস্ট (${reminderSoundLabel(soundId)})',
      details,
    );
  }

  int? _parseMinutes(String? hhmm) {
    if (hhmm == null || !RegExp(r'^\d{2}:\d{2}$').hasMatch(hhmm)) return null;
    final parts = hhmm.split(':').map(int.parse).toList();
    return parts[0] * 60 + parts[1];
  }

  bool _isInQuietRange(DateTime dt, String? from, String? to) {
    final f = _parseMinutes(from);
    final t = _parseMinutes(to);
    if (f == null || t == null || f == t) return false;
    final m = dt.hour * 60 + dt.minute;
    if (f < t) {
      return m >= f && m < t;
    }
    return m >= f || m < t;
  }
}
