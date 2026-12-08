import 'dart:async';
import 'dart:convert';
import 'dart:developer' as developer;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest_all.dart' as tz;
import 'package:timezone/timezone.dart' as tz;

import '../../domain/constants.dart';
import '../../domain/models.dart';
import 'notification_actions.dart';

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
    await _plugin.initialize(
      settings,
      // App in foreground (or alive): button taps arrive here.
      onDidReceiveNotificationResponse: (r) =>
          unawaited(handleNotificationResponse(r)),
      // App asleep / killed: button taps arrive in a background isolate.
      onDidReceiveBackgroundNotificationResponse: notificationTapBackground,
    );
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
    this.uid = '',
    this.force = false,
  }) : completer = Completer<NotificationSyncResult>();

  final bool enabled;
  final PlannerConfig config;
  final Map<String, CalState> calendar;
  final DateTime? nowOverride;
  final String uid;
  bool force;
  final Completer<NotificationSyncResult> completer;
}


class ReminderHealth {
  const ReminderHealth({
    required this.notificationsAllowed,
    required this.exactAlarmsAllowed,
    required this.batteryUnrestricted,
    required this.pendingReminderAlarms,
    required this.pendingTotal,
    this.nextReminder,
  });

  final DateTime? nextReminder;
  final bool notificationsAllowed;
  final bool exactAlarmsAllowed;
  final bool batteryUnrestricted;
  final int pendingReminderAlarms;
  final int pendingTotal;
}

class _Planned {
  _Planned({
    required this.kind,
    required this.id,
    required this.title,
    required this.body,
    required this.when,
    required this.details,
    this.match,
    this.payload,
    // ignore: unused_element_parameter
    this.alarmClock = false,
  });

  final bool alarmClock;
  final String kind;
  final int id;
  final String title;
  final String body;
  final DateTime when;
  final NotificationDetails details;
  final DateTimeComponents? match;
  final String? payload;

  String get fingerprint =>
      '$kind|$id|${when.millisecondsSinceEpoch}|$title|$body|${match?.name}|${payload ?? ''}|$alarmClock';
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
  String? _lastFingerprint;

  static const MethodChannel _native =
      MethodChannel('com.amolplanner.hasan/audio');

  /// Android may silently kill alarms of apps under battery optimization
  /// (Xiaomi / Oppo / Vivo / Samsung are the worst).
  Future<bool> isIgnoringBatteryOptimizations() async {
    try {
      return await _native.invokeMethod<bool>('isIgnoringBatteryOptimizations') ??
          true;
    } catch (_) {
      return true;
    }
  }

  Future<void> openBatteryOptimizationSettings() async {
    try {
      await _native.invokeMethod<void>('openBatteryOptimizationSettings');
    } catch (e, st) {
      _logError('Failed opening battery settings', e, st);
    }
  }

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
    String uid = '',
    bool force = false,
  }) {
    final req = _SyncRequest(
      enabled: enabled,
      config: config,
      calendar: calendar,
      nowOverride: nowOverride,
      uid: uid,
      force: force,
    );

    if (_activeSync != null) {
      final prev = _queuedSync;
      if (prev != null && prev.force) req.force = true;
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
            uid: req.uid,
            force: req.force,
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

  // ---- ID ranges (kept well under Android's ~500 concurrent alarm limit) ----
  static const int _calFirst = 100, _calLast = 199; // one-shot calendar tasks
  static const int _catFirst = 300, _catLast = 349; // daily category reminders
  static const int _habitFirst = 1000, _habitLast = 1149; // habit reminders
  static const int _debugId = 9000;
  static const int _habitRollingDays = 21;

  static const NotificationDetails _taskDetails = NotificationDetails(
    android: AndroidNotificationDetails(
      'amol_calendar_tasks',
      'Calendar & Habit Reminders',
      channelDescription: 'Scheduled reminders for calendar tasks and habits',
      importance: Importance.high,
      priority: Priority.high,
    ),
  );

  /// Habit reminders get their own (high importance) channel and the
  /// "Mark as done / Not done" buttons. The buttons run without opening the app.
  static const NotificationDetails _habitDetails = NotificationDetails(
    android: AndroidNotificationDetails(
      'amol_habits_v2',
      'অভ্যাস রিমাইন্ডার',
      channelDescription: 'অভ্যাসের রিমাইন্ডার ও সম্পন্ন/হয়নি বাটন',
      importance: Importance.max,
      priority: Priority.high,
      category: AndroidNotificationCategory.reminder,
      visibility: NotificationVisibility.public,
      autoCancel: true,
      actions: <AndroidNotificationAction>[
        AndroidNotificationAction(
          kActionHabitDone,
          '✔ সম্পন্ন',
          showsUserInterface: false,
          cancelNotification: true,
        ),
        AndroidNotificationAction(
          kActionHabitNotDone,
          '✘ হয়নি',
          showsUserInterface: false,
          cancelNotification: true,
        ),
      ],
    ),
  );

  static final RegExp _hhmm = RegExp(r'^\d{2}:\d{2}$');

  /// Next DateTime (> [now]) at [hh]:[mm]; when [weekday] (0=Sun..6=Sat) is
  /// given, also on that weekday.
  static DateTime _nextOccurrence(DateTime now, int hh, int mm, {int? weekday}) {
    for (var i = 0; i < 8; i++) {
      final c = DateTime(now.year, now.month, now.day + i, hh, mm);
      if (!c.isAfter(now)) continue;
      if (weekday != null && jsWeekday(c) != weekday) continue;
      return c;
    }
    return DateTime(now.year, now.month, now.day + 1, hh, mm);
  }

  Future<NotificationSyncResult> _performSync({
    required bool enabled,
    required PlannerConfig config,
    required Map<String, CalState> calendar,
    DateTime? nowOverride,
    String uid = '',
    bool force = false,
  }) async {
    await init();
    final nativeTz = await _backend.getLocalTimezone();
    if (nativeTz != null && nativeTz.isNotEmpty) {
      configureLocalTimezone(ianaId: nativeTz);
    }
    final errors = <String>[];

    if (!enabled) {
      try {
        await _backend.cancelAll();
      } catch (e, st) {
        _logError('Failed cancelling scheduled notifications', e, st);
        errors.add('cancelAll failed: $e');
      }
      _lastFingerprint = null;
      await _syncNativeReminders(config, false, errors);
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
      try {
        await _backend.cancelAll();
      } catch (_) {}
      _lastFingerprint = null;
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
    if (!exactPermitted) {
      const msg =
          'Exact alarm permission denied; falling back to inexact scheduling (reminders may be delayed).';
      _logWarning(msg);
      errors.add(msg);
    }

    final now = nowOverride ?? DateTime.now();
    // Interval reminders: always (re)arm; cheap and idempotent.
    await _syncNativeReminders(config, true, errors);
    final plan = await _buildPlan(
      now: now,
      config: config,
      calendar: calendar,
      uid: uid,
      errors: errors,
    );

    // Skip the cancel+reschedule cycle when nothing changed. Without this
    // every tab switch / Firestore snapshot wiped and re-created ~all alarms.
    final fingerprint = plan.map((p) => p.fingerprint).join('\n');
    final prev = lastSyncResult;
    if (!force &&
        _lastFingerprint == fingerprint &&
        prev != null &&
        prev.notificationsEnabled &&
        prev.failedCount == 0 &&
        prev.exactAlarmsPermitted == exactPermitted) {
      return prev;
    }

    try {
      await _backend.cancelAll();
    } catch (e, st) {
      _logError('Failed cancelling scheduled notifications', e, st);
      errors.add('cancelAll failed: $e');
    }

    var scheduledCount = 0;
    var failedCount = 0;
    for (final p in plan) {
      try {
        await _backend.zonedSchedule(
          id: p.id,
          title: p.title,
          body: p.body,
          scheduledDate: tz.TZDateTime.from(p.when, tz.local),
          notificationDetails: p.details,
          androidScheduleMode: (p.alarmClock && exactPermitted)
              ? AndroidScheduleMode.alarmClock
              : scheduleMode,
          matchDateTimeComponents: p.match,
          payload: p.payload,
        );
        scheduledCount++;
      } catch (e, st) {
        failedCount++;
        _logError('Failed scheduling "${p.title}" (id ${p.id})', e, st);
        errors.add('${p.kind}(${p.body}): $e');
      }
    }

    final result = NotificationSyncResult(
      notificationsEnabled: true,
      exactAlarmsPermitted: exactPermitted,
      usedInexactFallback: !exactPermitted,
      scheduledCount: scheduledCount,
      failedCount: failedCount,
      errors: errors,
    );
    lastSyncResult = result;
    _lastFingerprint = failedCount == 0 ? fingerprint : null;
    return result;
  }

  /// Hands the interval reminders to the native scheduler. Each reminder
  /// keeps exactly one pending exact alarm (its next slot) and re-arms itself
  /// every time it fires, so it keeps working for days with the app closed.
  Future<void> _syncNativeReminders(
    PlannerConfig config,
    bool enabled,
    List<String> errors,
  ) async {
    try {
      if (!enabled) {
        await _native.invokeMethod<bool>('clearReminders');
        return;
      }
      final list = <Map<String, dynamic>>[];
      for (final r in config.reminders.where((r) => r.enabled)) {
        final details = await _ensureReminderDetails(
          soundId: r.sound,
          soundUri: r.soundUri,
          audioStream: r.audioStream,
          displayMode: r.displayMode,
          errors: errors,
        );
        final interval = r.intervalMin.clamp(5, 720);
        list.add({
          'id': r.id,
          'title': 'Amol Planner · ${r.title}',
          'body': 'এখন ${r.title}-এর সময় হয়েছে',
          'intervalMin': interval,
          'startAt': r.startAt,
          'stopFrom': r.stopFrom,
          'stopTo': r.stopTo,
          'channelId': details.android?.channelId,
          // Alarm-clock alarms are exempt from Doze's ~9 min throttling.
          'alarmClock': interval <= 15,
        });
      }
      await _native.invokeMethod<bool>('setReminders', jsonEncode(list));
    } catch (e, st) {
      _logError('Failed syncing native reminders', e, st);
      errors.add('reminders: $e');
    }
  }

  Future<List<_Planned>> _buildPlan({
    required DateTime now,
    required PlannerConfig config,
    required Map<String, CalState> calendar,
    required String uid,
    required List<String> errors,
  }) async {
    final plan = <_Planned>[];

    // 1. Timed calendar tasks (one-shot). Earliest first, so if there are more
    //    than the alarm budget the soonest ones always win.
    final cal = <({DateTime at, String text})>[];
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
          if (tm == null || !_hhmm.hasMatch(tm)) continue;
          final p = tm.split(':').map(int.parse).toList();
          final at = DateTime(y, m0 + 1, d, p[0], p[1]);
          if (!at.isAfter(now)) continue;
          cal.add((at: at, text: task.t));
        }
      }
    }
    cal.sort((a, b) => a.at.compareTo(b.at));
    var calId = _calFirst;
    for (final c in cal) {
      if (calId > _calLast) break;
      plan.add(_Planned(
        kind: 'calendar',
        id: calId++,
        title: 'Amol Planner · ক্যালেন্ডারের কাজ',
        body: c.text,
        when: c.at,
        details: _taskDetails,
      ));
    }

    // 2. Category reminders: repeat daily at a fixed time, forever, offline.
    var catId = _catFirst;
    for (final cat in config.cats) {
      if (catId > _catLast) break;
      if (cat.ntf != true || cat.tm == null || !_hhmm.hasMatch(cat.tm!)) {
        continue;
      }
      final p = cat.tm!.split(':').map(int.parse).toList();
      plan.add(_Planned(
        kind: 'category',
        id: catId++,
        title: 'Amol Planner · ${cat.n}',
        body: '${cat.n} ক্যাটাগরির আমলগুলো সম্পন্ন করুন',
        when: _nextOccurrence(now, p[0], p[1]),
        details: _taskDetails,
        match: DateTimeComponents.time,
      ));
    }

    // 3. Habit reminders with "Mark as done / Not done" buttons.
    //    * Plain daily / weekly habits repeat natively (no app launch needed).
    //    * Habits with month / date-range / explicit-date rules are expanded
    //      into the next 21 matching days (refreshed whenever the app opens).
    var habitId = _habitFirst;
    habitOuter:
    for (final cat in config.cats) {
      for (final h in cat.h) {
        if (h.ntf != true || h.tm == null || !_hhmm.hasMatch(h.tm!)) continue;
        final p = h.tm!.split(':').map(int.parse).toList();
        final title = 'Amol Planner · ${cat.n}';
        final simple = (h.dates == null || h.dates!.isEmpty) &&
            (h.mo == null || h.mo!.isEmpty) &&
            (h.from == null || h.from!.isEmpty) &&
            (h.to == null || h.to!.isEmpty);

        void add(DateTime when, DateTimeComponents? match, String? iso) {
          if (habitId > _habitLast) return;
          plan.add(_Planned(
            kind: 'habit',
            id: habitId++,
            title: title,
            body: h.n,
            when: when,
            details: _habitDetails,
            match: match,
            payload: uid.isEmpty
                ? null
                : buildHabitPayload(uid: uid, habitId: h.id, isoDate: iso),
          ));
        }

        if (simple) {
          final days = h.dw.toSet();
          if (days.isEmpty || days.length >= 7) {
            add(_nextOccurrence(now, p[0], p[1]), DateTimeComponents.time, null);
          } else {
            final sorted = days.toList()..sort();
            for (final wd in sorted) {
              add(_nextOccurrence(now, p[0], p[1], weekday: wd),
                  DateTimeComponents.dayOfWeekAndTime, null);
            }
          }
        } else {
          for (var i = 0; i < _habitRollingDays; i++) {
            final day = DateTime(now.year, now.month, now.day + i);
            if (!isHabitScheduled(h, day.month - 1, day.day, day.year)) {
              continue;
            }
            final at = DateTime(day.year, day.month, day.day, p[0], p[1]);
            if (!at.isAfter(now)) continue;
            add(at, null, formatIso(day));
          }
        }
        if (habitId > _habitLast) {
          _logWarning('Habit alarm budget reached; remaining habits skipped.');
          break habitOuter;
        }
      }
    }

    // 4. Interval reminders are NOT scheduled here. They are handled by the
    //    native self-chaining scheduler (see _syncNativeReminders).

    return plan;
  }

  Future<NotificationDetails> _ensureReminderDetails({
    required String soundId,
    String? soundUri,
    required String audioStream,
    required String displayMode,
    List<String>? errors,
  }) async {
    final isPreset = isPresetReminderSound(soundId);
    final isCustom =
        soundId == 'custom' && soundUri != null && soundUri.isNotEmpty;
    final isRing = audioStream == 'ring';
    final isPopup = displayMode == 'popup';
    // Android freezes a channel's sound once created, so every distinct
    // sound / stream / display combination gets its own channel id.
    final soundKey = isPreset
        ? soundId
        : isCustom
            ? 'c${soundUri.hashCode.toUnsigned(32).toRadixString(16)}'
            : 'default';
    final channelId =
        'amol_zikr_v3_${soundKey}_${isRing ? 'ring' : 'notif'}_${isPopup ? 'popup' : 'panel'}';
    final channelName =
        'রিমাইন্ডার (${isCustom ? 'নিজের সাউন্ড' : reminderSoundLabel(soundId)} · ${isRing ? 'রিং' : 'নোটিফিকেশন'})';
    final usage = isRing
        ? AudioAttributesUsage.notificationRingtone
        : AudioAttributesUsage.notification;
    final AndroidNotificationSound? sound = isPreset
        ? RawResourceAndroidNotificationSound(soundId)
        : isCustom
            ? UriAndroidNotificationSound(soundUri)
            : null;
    // Always heads-up so the sound is never skipped as a "silent" low-priority
    // notification on Samsung / Xiaomi.
    final importance = isPopup ? Importance.max : Importance.high;

    try {
      await _backend.createNotificationChannel(
        AndroidNotificationChannel(
          channelId,
          channelName,
          description: 'নির্ধারিত বিরতিতে যিকির ও আমলের রিমাইন্ডার',
          importance: importance,
          playSound: true,
          sound: sound,
          enableVibration: true,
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
        priority: isPopup ? Priority.max : Priority.high,
        playSound: true,
        sound: sound,
        enableVibration: true,
        audioAttributesUsage: usage,
        fullScreenIntent: isPopup,
        category: isPopup
            ? AndroidNotificationCategory.alarm
            : AndroidNotificationCategory.reminder,
        visibility: NotificationVisibility.public,
      ),
    );
  }

  /// Removes EVERY scheduled alarm (plugin + native reminders). Used on
  /// sign-out so one account's reminders never fire for another user.
  Future<void> clearAll() async {
    try {
      await init();
      await _backend.cancelAll();
    } catch (e, st) {
      _logError('Failed cancelling notifications on clearAll', e, st);
    }
    try {
      await _native.invokeMethod<bool>('clearReminders');
    } catch (e, st) {
      _logError('Failed clearing native reminders', e, st);
    }
    _lastFingerprint = null;
    lastSyncResult = null;
  }

  /// Plays the selected sound immediately (no notification), on the
  /// volume stream chosen in the reminder settings.
  Future<void> previewSound({
    required String soundId,
    String? soundUri,
    required String audioStream,
  }) async {
    try {
      await _native.invokeMethod<void>('playSound', {
        'soundId': soundId,
        'soundUri': soundUri,
        'audioStream': audioStream,
      });
    } catch (e, st) {
      _logError('Failed previewing sound', e, st);
    }
  }

  /// Snapshot used by the reminders screen to explain why alarms may not fire.
  Future<ReminderHealth> reminderHealth() async {
    await init();
    var pendingTotal = 0;
    try {
      pendingTotal = (await _backend.pendingNotificationRequests()).length;
    } catch (_) {}
    var armed = 0;
    DateTime? next;
    try {
      final res = await _native.invokeMethod<List<dynamic>>('getReminderStatus');
      for (final e in res ?? const <dynamic>[]) {
        final ms = (e as Map)['next'] as int;
        armed++;
        final t = DateTime.fromMillisecondsSinceEpoch(ms);
        if (next == null || t.isBefore(next)) next = t;
      }
    } catch (_) {}
    return ReminderHealth(
      notificationsAllowed: await areNotificationsEnabled(),
      exactAlarmsAllowed: await canScheduleExactNotifications(),
      batteryUnrestricted: await isIgnoringBatteryOptimizations(),
      pendingReminderAlarms: armed,
      pendingTotal: pendingTotal,
      nextReminder: next,
    );
  }

  /// Copies a user-picked audio file into the system media store
  /// (Notifications/AmolPlanner) so the notification system can play it.
  /// Returns the content:// URI, or null when unsupported (Android < 10).
  Future<String?> importCustomSound(String path, String displayName) async {
    try {
      return await _native.invokeMethod<String>('importSound', {
        'path': path,
        'name': displayName,
      });
    } catch (e, st) {
      _logError('Failed importing custom sound', e, st);
      return null;
    }
  }

  /// Posts a REAL notification right now through the same channel the
  /// reminder will use, so the test reflects the actual sound, volume
  /// stream and display mode.
  Future<void> testReminderNotification({
    required String title,
    required String soundId,
    String? soundUri,
    String audioStream = 'notification',
    String displayMode = 'panel',
  }) async {
    await init();
    try {
      final details = await _ensureReminderDetails(
        soundId: soundId,
        soundUri: soundUri,
        audioStream: audioStream,
        displayMode: displayMode,
      );
      await _backend.show(
        id: _debugId + 1,
        title: 'Amol Planner · $title',
        body: 'এটি একটি টেস্ট রিমাইন্ডার',
        notificationDetails: details,
      );
    } catch (e, st) {
      _logError('Failed showing test notification', e, st);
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
        id: _debugId,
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
