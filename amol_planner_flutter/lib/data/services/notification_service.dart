import 'dart:async';
import 'dart:developer' as developer;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest_all.dart' as tz;
import 'package:timezone/timezone.dart' as tz;

import '../../domain/constants.dart';
import '../../domain/models.dart';

class NotificationSyncResult {
  const NotificationSyncResult({
    required this.notificationsEnabled,
    required this.exactAlarmsPermitted,
    required this.usedInexactFallback,
    required this.scheduledCount,
    required this.failedCount,
    required this.errors,
  });

  final bool notificationsEnabled;
  final bool exactAlarmsPermitted;
  final bool usedInexactFallback;
  final int scheduledCount;
  final int failedCount;
  final List<String> errors;

  bool get isExactAndComplete =>
      notificationsEnabled && exactAlarmsPermitted && failedCount == 0;
}

abstract class NotificationBackend {
  Future<void> initialize();
  Future<String?> getLocalTimezone();
  Future<bool> areNotificationsEnabled();
  Future<bool> requestNotificationsPermission();
  Future<bool> canScheduleExactNotifications();
  Future<bool> requestExactAlarmsPermission();
  Future<void> createNotificationChannel(AndroidNotificationChannel channel);
  Future<void> cancelAll();
  Future<void> zonedSchedule({
    required int id,
    required String? title,
    required String? body,
    required tz.TZDateTime scheduledDate,
    required NotificationDetails notificationDetails,
    required AndroidScheduleMode androidScheduleMode,
    DateTimeComponents? matchDateTimeComponents,
    String? payload,
  });
  Future<void> show({
    required int id,
    required String? title,
    required String? body,
    required NotificationDetails notificationDetails,
  });
  Future<List<PendingNotificationRequest>> pendingNotificationRequests();
  Future<void> playPresetSound(String soundId, String audioStream);
}

class _FlutterNotificationBackend implements NotificationBackend {
  _FlutterNotificationBackend(this._plugin, this._audioChannel);

  final FlutterLocalNotificationsPlugin _plugin;
  final MethodChannel _audioChannel;

  AndroidFlutterLocalNotificationsPlugin? get _android =>
      _plugin.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();

  @override
  Future<void> initialize() async {
    const android = AndroidInitializationSettings('@mipmap/ic_launcher');
    const settings = InitializationSettings(android: android);
    await _plugin.initialize(settings);
  }

  @override
  Future<String?> getLocalTimezone() async {
    try {
      return await _audioChannel.invokeMethod<String>('getLocalTimezone');
    } catch (e, st) {
      developer.log(
        'Failed to query native device timezone',
        name: 'NotificationService',
        error: e,
        stackTrace: st,
      );
      return null;
    }
  }

  @override
  Future<bool> areNotificationsEnabled() async {
    return await _android?.areNotificationsEnabled() ?? true;
  }

  @override
  Future<bool> requestNotificationsPermission() async {
    return await _android?.requestNotificationsPermission() ?? true;
  }

  @override
  Future<bool> canScheduleExactNotifications() async {
    return await _android?.canScheduleExactNotifications() ?? true;
  }

  @override
  Future<bool> requestExactAlarmsPermission() async {
    return await _android?.requestExactAlarmsPermission() ?? false;
  }

  @override
  Future<void> createNotificationChannel(
    AndroidNotificationChannel channel,
  ) async {
    await _android?.createNotificationChannel(channel);
  }

  @override
  Future<void> cancelAll() => _plugin.cancelAll();

  @override
  Future<void> zonedSchedule({
    required int id,
    required String? title,
    required String? body,
    required tz.TZDateTime scheduledDate,
    required NotificationDetails notificationDetails,
    required AndroidScheduleMode androidScheduleMode,
    DateTimeComponents? matchDateTimeComponents,
    String? payload,
  }) {
    return _plugin.zonedSchedule(
      id,
      title,
      body,
      scheduledDate,
      notificationDetails,
      androidScheduleMode: androidScheduleMode,
      uiLocalNotificationDateInterpretation:
          UILocalNotificationDateInterpretation.absoluteTime,
      matchDateTimeComponents: matchDateTimeComponents,
      payload: payload,
    );
  }

  @override
  Future<void> show({
    required int id,
    required String? title,
    required String? body,
    required NotificationDetails notificationDetails,
  }) {
    return _plugin.show(id, title, body, notificationDetails);
  }

  @override
  Future<List<PendingNotificationRequest>> pendingNotificationRequests() =>
      _plugin.pendingNotificationRequests();

  @override
  Future<void> playPresetSound(String soundId, String audioStream) async {
    await _audioChannel.invokeMethod<void>('playSound', {
      'soundId': soundId,
      'audioStream': audioStream,
    });
  }
}

class _SyncRequest {
  _SyncRequest({
    required this.enabled,
    required this.config,
    required this.calendar,
    this.nowOverride,
  }) : completer = Completer<NotificationSyncResult>();

  final bool enabled;
  final PlannerConfig config;
  final Map<String, CalState> calendar;
  final DateTime? nowOverride;
  final Completer<NotificationSyncResult> completer;
}

class NotificationService {
  NotificationService({NotificationBackend? backend})
      : _backend = backend ??
            _FlutterNotificationBackend(
              FlutterLocalNotificationsPlugin(),
              const MethodChannel('com.amolplanner.hasan/audio'),
            );

  final NotificationBackend _backend;
  bool _initialized = false;
  static bool _tzInitialized = false;
  Future<void>? _activeSync;
  _SyncRequest? _queuedSync;

  NotificationSyncResult? lastSyncResult;

  static void _ensureTzDatabase() {
    if (_tzInitialized) return;
    tz.initializeTimeZones();
    _tzInitialized = true;
  }

  Future<void> init() async {
    if (_initialized) return;
    _ensureTzDatabase();
    final nativeTz = await _backend.getLocalTimezone();
    configureLocalTimezone(ianaId: nativeTz);
    await _backend.initialize();
    _initialized = true;
  }

  /// Configures [tz.local] from [ianaId] when valid, otherwise falls back to
  /// matching the current system offset.
  @visibleForTesting
  void configureLocalTimezone({String? ianaId}) {
    _ensureTzDatabase();
    if (ianaId != null && ianaId.isNotEmpty) {
      try {
        tz.setLocalLocation(tz.getLocation(ianaId));
        return;
      } catch (e, st) {
        _logError('Unknown IANA timezone "$ianaId", falling back to offset', e, st);
      }
    }
    final offsetMs = DateTime.now().timeZoneOffset.inMilliseconds;
    final match = tz.timeZoneDatabase.locations.values.firstWhere(
      (loc) => loc.currentTimeZone.offset == offsetMs,
      orElse: () => tz.UTC,
    );
    tz.setLocalLocation(match);
  }

  Future<bool> areNotificationsEnabled() async {
    await init();
    try {
      return await _backend.areNotificationsEnabled();
    } catch (e, st) {
      _logError('Failed checking notification permission', e, st);
      return false;
    }
  }

  Future<bool> requestNotificationPermission() async {
    await init();
    try {
      return await _backend.requestNotificationsPermission();
    } catch (e, st) {
      _logError('Failed requesting notification permission', e, st);
      return false;
    }
  }

  Future<bool> canScheduleExactNotifications() async {
    await init();
    try {
      return await _backend.canScheduleExactNotifications();
    } catch (e, st) {
      _logError('Failed checking exact-alarm permission', e, st);
      return false;
    }
  }

  Future<bool> requestExactAlarmsPermission() async {
    await init();
    try {
      final granted = await _backend.requestExactAlarmsPermission();
      return granted || await _backend.canScheduleExactNotifications();
    } catch (e, st) {
      _logError('Failed requesting exact-alarm permission', e, st);
      return false;
    }
  }

  /// Legacy combined helper kept for callers expecting a single call,
  /// while keeping notification & exact-alarm checks separate underneath.
  Future<bool> requestPermission() async {
    return requestNotificationPermission();
  }

  /// Serializes and coalesces concurrent sync calls so an overlapping sync
  /// never cancels another sync's newly scheduled notifications.
  Future<NotificationSyncResult> syncScheduledTasks({
    required bool enabled,
    required PlannerConfig config,
    required Map<String, CalState> calendar,
    DateTime? nowOverride,
  }) {
    final req = _SyncRequest(
      enabled: enabled,
      config: config,
      calendar: calendar,
      nowOverride: nowOverride,
    );

    if (_activeSync != null) {
      // Coalesce any older queued request: resolve it with the same trailing
      // sync result once the latest state finishes syncing.
      final prev = _queuedSync;
      _queuedSync = req;
      if (prev != null && !prev.completer.isCompleted) {
        req.completer.future.then(
          (res) {
            if (!prev.completer.isCompleted) prev.completer.complete(res);
          },
          onError: (Object e, StackTrace st) {
            if (!prev.completer.isCompleted) prev.completer.completeError(e, st);
          },
        );
      }
      return req.completer.future;
    }

    _activeSync = _drainSyncQueue(req);
    return req.completer.future;
  }

  Future<void> _drainSyncQueue(_SyncRequest initial) async {
    _SyncRequest? current = initial;
    try {
      while (current != null) {
        final req = current;
        try {
          final res = await _performSync(
            enabled: req.enabled,
            config: req.config,
            calendar: req.calendar,
            nowOverride: req.nowOverride,
          );
          if (!req.completer.isCompleted) {
            req.completer.complete(res);
          }
        } catch (e, st) {
          if (!req.completer.isCompleted) {
            req.completer.completeError(e, st);
          }
        }
        current = _queuedSync;
        _queuedSync = null;
      }
    } finally {
      _activeSync = null;
    }
  }

  Future<NotificationSyncResult> _performSync({
    required bool enabled,
    required PlannerConfig config,
    required Map<String, CalState> calendar,
    DateTime? nowOverride,
  }) async {
    await init();
    // Refresh device timezone in case timezone or DST changed while running.
    final nativeTz = await _backend.getLocalTimezone();
    if (nativeTz != null && nativeTz.isNotEmpty) {
      configureLocalTimezone(ianaId: nativeTz);
    }
    final errors = <String>[];

    try {
      await _backend.cancelAll();
    } catch (e, st) {
      _logError('Failed cancelling scheduled notifications', e, st);
      errors.add('cancelAll failed: $e');
    }

    if (!enabled) {
      final result = NotificationSyncResult(
        notificationsEnabled: false,
        exactAlarmsPermitted: await canScheduleExactNotifications(),
        usedInexactFallback: false,
        scheduledCount: 0,
        failedCount: errors.length,
        errors: errors,
      );
      lastSyncResult = result;
      return result;
    }

    final hasPerm = await areNotificationsEnabled();
    if (!hasPerm) {
      const msg = 'Notification permission denied; skipping scheduling.';
      _logWarning(msg);
      errors.add(msg);
      final result = NotificationSyncResult(
        notificationsEnabled: false,
        exactAlarmsPermitted: await canScheduleExactNotifications(),
        usedInexactFallback: false,
        scheduledCount: 0,
        failedCount: 0,
        errors: errors,
      );
      lastSyncResult = result;
      return result;
    }

    final exactPermitted = await canScheduleExactNotifications();
    final scheduleMode = exactPermitted
        ? AndroidScheduleMode.exactAllowWhileIdle
        : AndroidScheduleMode.inexactAllowWhileIdle;
    final usedInexactFallback = !exactPermitted;

    if (!exactPermitted) {
      const msg =
          'Exact alarm permission denied; falling back to inexact scheduling (reminders may be delayed).';
      _logWarning(msg);
      errors.add(msg);
    }

    final now = nowOverride ?? DateTime.now();
    const taskDetails = NotificationDetails(
      android: AndroidNotificationDetails(
        'amol_calendar_tasks',
        'Calendar & Habit Reminders',
        channelDescription: 'Scheduled reminders for calendar tasks and habits',
        importance: Importance.high,
        priority: Priority.high,
      ),
    );

    var scheduledCount = 0;
    var failedCount = 0;

    // 1. Timed Calendar Tasks: IDs 100..299
    var calId = 100;
    calOuter:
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
          if (calId > 299) break calOuter;
          if (task.d || task.ntf == false) continue;
          final tm = task.tm;
          if (tm == null || !RegExp(r'^\d{2}:\d{2}$').hasMatch(tm)) continue;
          final tParts = tm.split(':').map(int.parse).toList();
          final scheduled = DateTime(y, m0 + 1, d, tParts[0], tParts[1]);
          if (!scheduled.isAfter(now)) continue;

          try {
            await _backend.zonedSchedule(
              id: calId++,
              title: 'Amol Planner · ক্যালেন্ডারের কাজ',
              body: task.t,
              scheduledDate: tz.TZDateTime.from(scheduled, tz.local),
              notificationDetails: taskDetails,
              androidScheduleMode: scheduleMode,
            );
            scheduledCount++;
          } catch (e, st) {
            failedCount++;
            _logError('Failed scheduling calendar task "${task.t}"', e, st);
            errors.add('calendar(${task.t}): $e');
          }
        }
      }
    }

    // 2. Category Recurring Reminders: IDs 300..399
    var catId = 300;
    for (final cat in config.cats) {
      if (catId > 399) break;
      if (cat.ntf != true || cat.tm == null) continue;
      if (!RegExp(r'^\d{2}:\d{2}$').hasMatch(cat.tm!)) continue;
      final tParts = cat.tm!.split(':').map(int.parse).toList();
      var next = DateTime(now.year, now.month, now.day, tParts[0], tParts[1]);
      if (!next.isAfter(now)) next = next.add(const Duration(days: 1));
      try {
        await _backend.zonedSchedule(
          id: catId++,
          title: 'Amol Planner · ${cat.n}',
          body: '${cat.n} ক্যাটাগরির আমলগুলো সম্পন্ন করুন',
          scheduledDate: tz.TZDateTime.from(next, tz.local),
          notificationDetails: taskDetails,
          androidScheduleMode: scheduleMode,
          matchDateTimeComponents: DateTimeComponents.time,
        );
        scheduledCount++;
      } catch (e, st) {
        failedCount++;
        _logError('Failed scheduling category "${cat.n}"', e, st);
        errors.add('category(${cat.n}): $e');
      }
    }

    // 3. Individual Habit Recurring Reminders: IDs 400..599
    var habitId = 400;
    habitOuter:
    for (final cat in config.cats) {
      for (final h in cat.h) {
        if (habitId > 599) break habitOuter;
        if (h.ntf != true || h.tm == null) continue;
        if (!RegExp(r'^\d{2}:\d{2}$').hasMatch(h.tm!)) continue;
        final tParts = h.tm!.split(':').map(int.parse).toList();
        var next = DateTime(now.year, now.month, now.day, tParts[0], tParts[1]);
        if (!next.isAfter(now)) next = next.add(const Duration(days: 1));
        try {
          await _backend.zonedSchedule(
            id: habitId++,
            title: 'Amol Planner · ${cat.n}',
            body: h.n,
            scheduledDate: tz.TZDateTime.from(next, tz.local),
            notificationDetails: taskDetails,
            androidScheduleMode: scheduleMode,
            matchDateTimeComponents: DateTimeComponents.time,
          );
          scheduledCount++;
        } catch (e, st) {
          failedCount++;
          _logError('Failed scheduling habit "${h.n}"', e, st);
          errors.add('habit(${h.n}): $e');
        }
      }
    }

    // 4. Dedicated Zikr / Custom Interval Reminders: IDs 600..999
    // Strictly schedules future slots (> now) over a 72h horizon, skipping quiet hours,
    // while fairly distributing IDs within Android's alarm budget.
    var zikrNotifId = 600;
    final activeReminders = config.reminders.where((r) => r.enabled).toList();
    if (activeReminders.isNotEmpty) {
      final horizon = now.add(const Duration(hours: 72));
      final perReminderCap =
          (400 ~/ activeReminders.length).clamp(12, 72);
      for (final r in activeReminders) {
        if (zikrNotifId > 999) break;
        final details = await _ensureReminderDetails(
          soundId: r.sound,
          audioStream: r.audioStream,
          displayMode: r.displayMode,
          errors: errors,
        );
        final step = Duration(minutes: r.intervalMin.clamp(5, 720));
        var slot = now.add(step);
        var countForReminder = 0;
        while (slot.isBefore(horizon) &&
            countForReminder < perReminderCap &&
            zikrNotifId <= 999) {
          if (slot.isAfter(now) && !isInQuietRange(slot, r.stopFrom, r.stopTo)) {
            try {
              await _backend.zonedSchedule(
                id: zikrNotifId++,
                title: 'Amol Planner · ${r.title}',
                body: 'এখন ${r.title}-এর সময় হয়েছে',
                scheduledDate: tz.TZDateTime.from(slot, tz.local),
                notificationDetails: details,
                androidScheduleMode: scheduleMode,
              );
              scheduledCount++;
              countForReminder++;
            } catch (e, st) {
              failedCount++;
              _logError('Failed scheduling zikr reminder "${r.title}"', e, st);
              errors.add('zikr(${r.title}): $e');
            }
          }
          slot = slot.add(step);
        }
      }
    }

    final result = NotificationSyncResult(
      notificationsEnabled: true,
      exactAlarmsPermitted: exactPermitted,
      usedInexactFallback: usedInexactFallback,
      scheduledCount: scheduledCount,
      failedCount: failedCount,
      errors: errors,
    );
    lastSyncResult = result;
    return result;
  }

  Future<NotificationDetails> _ensureReminderDetails({
    required String soundId,
    required String audioStream,
    required String displayMode,
    List<String>? errors,
  }) async {
    final isPreset = soundId == 'darud_ar' ||
        soundId == 'darud_bn' ||
        soundId == 'darud_swa';
    final isRing = audioStream == 'ring';
    final isPopup = displayMode == 'popup';
    final channelId =
        'amol_zikr_v2_${isPreset ? soundId : 'default'}_${isRing ? 'ring' : 'notif'}_${isPopup ? 'popup' : 'panel'}';
    final channelName =
        'রিমাইন্ডার (${reminderSoundLabel(soundId)} · ${isRing ? 'রিং' : 'নোটিফিকেশন'})';
    final usage = isRing
        ? AudioAttributesUsage.notificationRingtone
        : AudioAttributesUsage.notification;
    final sound = isPreset ? RawResourceAndroidNotificationSound(soundId) : null;
    final importance = isPopup ? Importance.max : Importance.defaultImportance;

    try {
      await _backend.createNotificationChannel(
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
    } catch (e, st) {
      _logError('Failed creating notification channel "$channelId"', e, st);
      errors?.add('channel($channelId): $e');
    }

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
      await _backend.playPresetSound(soundId, audioStream);
    } catch (e, st) {
      _logError('Failed playing sound preview "$soundId"', e, st);
    }
  }

  /// Debug helper: schedules a single notification [delay] (1-2 minutes) from now
  /// using exact mode when permitted (or reporting inexact fallback when denied).
  Future<NotificationSyncResult> scheduleDebugNotification({
    Duration delay = const Duration(minutes: 1),
    String soundId = 'darud_ar',
    String audioStream = 'notification',
    String displayMode = 'panel',
    DateTime? nowOverride,
  }) async {
    await init();
    final errors = <String>[];
    final hasPerm = await areNotificationsEnabled();
    final exactPermitted = await canScheduleExactNotifications();
    if (!hasPerm) {
      const msg = 'Notification permission denied for debug notification.';
      _logWarning(msg);
      errors.add(msg);
      return NotificationSyncResult(
        notificationsEnabled: false,
        exactAlarmsPermitted: exactPermitted,
        usedInexactFallback: false,
        scheduledCount: 0,
        failedCount: 0,
        errors: errors,
      );
    }

    final mode = exactPermitted
        ? AndroidScheduleMode.exactAllowWhileIdle
        : AndroidScheduleMode.inexactAllowWhileIdle;
    if (!exactPermitted) {
      const msg =
          'Exact alarm permission denied; debug notification scheduled inexactly and may be delayed.';
      _logWarning(msg);
      errors.add(msg);
    }

    final details = await _ensureReminderDetails(
      soundId: soundId,
      audioStream: audioStream,
      displayMode: displayMode,
      errors: errors,
    );
    final target = (nowOverride ?? DateTime.now()).add(delay);
    var failedCount = 0;
    var scheduledCount = 0;
    try {
      await _backend.zonedSchedule(
        id: 1000,
        title: 'Amol Planner · টেস্ট রিমাইন্ডার',
        body: 'নির্ধারিত ${delay.inMinutes} মিনিট পরের টেস্ট নোটিফিকেশন',
        scheduledDate: tz.TZDateTime.from(target, tz.local),
        notificationDetails: details,
        androidScheduleMode: mode,
      );
      scheduledCount = 1;
    } catch (e, st) {
      failedCount = 1;
      _logError('Failed scheduling debug notification', e, st);
      errors.add('debug: $e');
    }

    return NotificationSyncResult(
      notificationsEnabled: true,
      exactAlarmsPermitted: exactPermitted,
      usedInexactFallback: !exactPermitted,
      scheduledCount: scheduledCount,
      failedCount: failedCount,
      errors: errors,
    );
  }

  Future<List<PendingNotificationRequest>> getPendingNotifications() async {
    await init();
    return _backend.pendingNotificationRequests();
  }

  static int? _parseMinutes(String? hhmm) {
    if (hhmm == null || !RegExp(r'^\d{2}:\d{2}$').hasMatch(hhmm)) return null;
    final parts = hhmm.split(':').map(int.parse).toList();
    return parts[0] * 60 + parts[1];
  }

  /// Returns true when [dt] falls inside [from]..[to) quiet hours.
  /// Supports both same-day (e.g. 13:00-15:00) and overnight (e.g. 22:00-05:00).
  static bool isInQuietRange(DateTime dt, String? from, String? to) {
    final f = _parseMinutes(from);
    final t = _parseMinutes(to);
    if (f == null || t == null || f == t) return false;
    final m = dt.hour * 60 + dt.minute;
    if (f < t) {
      return m >= f && m < t;
    }
    return m >= f || m < t;
  }

  static void _logWarning(String message) {
    developer.log(message, name: 'NotificationService', level: 900);
    debugPrint('[NotificationService] WARN: $message');
  }

  static void _logError(String message, Object error, StackTrace stackTrace) {
    developer.log(
      message,
      name: 'NotificationService',
      level: 1000,
      error: error,
      stackTrace: stackTrace,
    );
    debugPrint('[NotificationService] ERROR: $message ($error)');
  }
}
