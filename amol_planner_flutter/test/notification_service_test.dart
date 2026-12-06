import 'dart:async';
import 'dart:convert';

import 'package:amol_planner/data/repositories/planner_repository.dart';
import 'package:amol_planner/data/services/firestore_service.dart';
import 'package:amol_planner/data/services/notification_service.dart';
import 'package:amol_planner/domain/constants.dart';
import 'package:amol_planner/domain/models.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:timezone/timezone.dart' as tz;

class _ScheduledCall {
  _ScheduledCall({
    required this.id,
    required this.title,
    required this.body,
    required this.scheduledDate,
    required this.mode,
    required this.channelId,
  });

  final int id;
  final String? title;
  final String? body;
  final tz.TZDateTime scheduledDate;
  final AndroidScheduleMode mode;
  final String? channelId;
}

class _FakeNotificationBackend implements NotificationBackend {
  bool notificationsEnabled = true;
  bool exactAlarmsPermitted = true;
  bool requestNotifResult = true;
  bool requestExactResult = true;
  String? nativeTimezone = 'Asia/Dhaka';
  bool throwOnSchedule = false;

  int cancelAllCount = 0;
  final List<_ScheduledCall> scheduled = [];
  final List<AndroidNotificationChannel> createdChannels = [];

  @override
  Future<void> initialize() async {}

  @override
  Future<String?> getLocalTimezone() async => nativeTimezone;

  @override
  Future<bool> areNotificationsEnabled() async => notificationsEnabled;

  @override
  Future<bool> requestNotificationsPermission() async => requestNotifResult;

  @override
  Future<bool> canScheduleExactNotifications() async => exactAlarmsPermitted;

  @override
  Future<bool> requestExactAlarmsPermission() async {
    if (requestExactResult) {
      exactAlarmsPermitted = true;
    }
    return requestExactResult;
  }

  @override
  Future<void> createNotificationChannel(
    AndroidNotificationChannel channel,
  ) async {
    createdChannels.add(channel);
  }

  @override
  Future<void> cancelAll() async {
    cancelAllCount++;
    scheduled.clear();
  }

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
  }) async {
    if (throwOnSchedule) {
      throw StateError('Simulated schedule failure');
    }
    scheduled.add(
      _ScheduledCall(
        id: id,
        title: title,
        body: body,
        scheduledDate: scheduledDate,
        mode: androidScheduleMode,
        channelId: notificationDetails.android?.channelId,
      ),
    );
  }

  @override
  Future<void> show({
    required int id,
    required String? title,
    required String? body,
    required NotificationDetails notificationDetails,
  }) async {}

  @override
  Future<List<PendingNotificationRequest>> pendingNotificationRequests() async {
    return scheduled
        .map((s) => PendingNotificationRequest(s.id, s.title, s.body, null))
        .toList();
  }

  @override
  Future<void> playPresetSound(String soundId, String audioStream) async {}
}

class _FakeSnapshotMetadata implements SnapshotMetadata {
  _FakeSnapshotMetadata({this.hasPendingWrites = false});

  @override
  final bool hasPendingWrites;

  @override
  bool get isFromCache => false;
}

// ignore: subtype_of_sealed_class
class _FakeDocumentSnapshot
    implements DocumentSnapshot<Map<String, dynamic>> {
  _FakeDocumentSnapshot(this._data, {bool hasPendingWrites = false})
      : _meta = _FakeSnapshotMetadata(hasPendingWrites: hasPendingWrites);

  final Map<String, dynamic>? _data;
  final SnapshotMetadata _meta;

  @override
  bool get exists => _data != null;

  @override
  Map<String, dynamic>? data() => _data;

  @override
  SnapshotMetadata get metadata => _meta;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeQuerySnapshot implements QuerySnapshot<Map<String, dynamic>> {
  _FakeQuerySnapshot({bool hasPendingWrites = false})
      : _meta = _FakeSnapshotMetadata(hasPendingWrites: hasPendingWrites);

  final SnapshotMetadata _meta;

  @override
  List<DocumentChange<Map<String, dynamic>>> get docChanges => const [];

  @override
  SnapshotMetadata get metadata => _meta;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeFirestoreService implements FirestoreService {
  final cfgCtrl = StreamController<DocumentSnapshot<Map<String, dynamic>>>.broadcast();
  final habitsCtrl = StreamController<QuerySnapshot<Map<String, dynamic>>>.broadcast();
  final calCtrl = StreamController<QuerySnapshot<Map<String, dynamic>>>.broadcast();

  @override
  Stream<DocumentSnapshot<Map<String, dynamic>>> watchConfig(String uid) =>
      cfgCtrl.stream;

  @override
  Stream<QuerySnapshot<Map<String, dynamic>>> watchHabits(String uid) =>
      habitsCtrl.stream;

  @override
  Stream<QuerySnapshot<Map<String, dynamic>>> watchCalendar(String uid) =>
      calCtrl.stream;

  @override
  Future<void> saveConfig(String uid, Map<String, dynamic> data) async {}

  @override
  Future<void> saveMonth(String uid, String key, Map<String, dynamic> data) async {}

  @override
  Future<void> saveCalendar(String uid, String key, Map<String, dynamic> data) async {}

  void dispose() {
    cfgCtrl.close();
    habitsCtrl.close();
    calCtrl.close();
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const audioChannel = MethodChannel('com.amolplanner.hasan/audio');
  final nativeReminders = <Map<String, dynamic>>[];

  setUp(() {
    nativeReminders.clear();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(audioChannel, (call) async {
      if (call.method == 'setReminders') {
        final decoded = jsonDecode(call.arguments as String) as List<dynamic>;
        nativeReminders
          ..clear()
          ..addAll(decoded.map((e) => Map<String, dynamic>.from(e as Map)));
        return true;
      }
      if (call.method == 'clearReminders') {
        nativeReminders.clear();
        return true;
      }
      if (call.method == 'isIgnoringBatteryOptimizations') {
        return true;
      }
      return null;
    });
  });

  group('NotificationService exact permission & scheduling', () {
    test('uses exactAllowWhileIdle when exact alarms are permitted', () async {
      final backend = _FakeNotificationBackend()
        ..notificationsEnabled = true
        ..exactAlarmsPermitted = true;
      final service = NotificationService(backend: backend);

      final now = DateTime(2026, 12, 5, 10, 0);
      final cfg = PlannerConfig(
        ntf: true,
        cats: [
          CategoryGroup(
            n: 'ফজর',
            tm: '05:15',
            ntf: true,
            h: [Habit(id: 'h1', n: 'তাসবীহ', tm: '12:30', ntf: true)],
          ),
        ],
        reminders: [
          ZikrReminder(
            id: 'r1',
            title: 'দরুদ রিমাইন্ডার',
            enabled: true,
            intervalMin: 120,
            stopFrom: null,
            stopTo: null,
            sound: 'darud_ar',
            audioStream: 'ring',
            displayMode: 'popup',
          ),
        ],
      );

      final result = await service.syncScheduledTasks(
        enabled: true,
        config: cfg,
        calendar: {},
        nowOverride: now,
      );

      expect(result.isExactAndComplete, isTrue);
      expect(result.usedInexactFallback, isFalse);
      expect(result.scheduledCount, 2);
      expect(nativeReminders.length, 1);
      expect(
        backend.scheduled.every((s) => s.mode == AndroidScheduleMode.exactAllowWhileIdle),
        isTrue,
      );
      expect(
        backend.scheduled.map((s) => s.id).toSet().length,
        backend.scheduled.length,
      );
    });

    test('reports inexact fallback instead of false success when exact alarms denied', () async {
      final backend = _FakeNotificationBackend()
        ..notificationsEnabled = true
        ..exactAlarmsPermitted = false
        ..requestExactResult = false;
      final service = NotificationService(backend: backend);

      final cfg = PlannerConfig(
        ntf: true,
        cats: [CategoryGroup(n: 'ফজর', tm: '05:15', ntf: true, h: [])],
        reminders: [],
      );

      final result = await service.syncScheduledTasks(
        enabled: true,
        config: cfg,
        calendar: {},
        nowOverride: DateTime(2026, 12, 5, 4, 0),
      );

      expect(result.notificationsEnabled, isTrue);
      expect(result.exactAlarmsPermitted, isFalse);
      expect(result.usedInexactFallback, isTrue);
      expect(result.isExactAndComplete, isFalse);
      expect(result.errors.join(' '), contains('delayed'));
      expect(
        backend.scheduled.single.mode,
        AndroidScheduleMode.inexactAllowWhileIdle,
      );

      final granted = await service.requestExactAlarmsPermission();
      expect(granted, isFalse);
    });

    test('does not skip later reminder types when calendar tasks hit cap', () async {
      final backend = _FakeNotificationBackend();
      final service = NotificationService(backend: backend);
      final now = DateTime(2026, 12, 5, 8, 0);

      // 210 future calendar tasks (> 200 cap for IDs 100..299)
      final tasks = List.generate(
        210,
        (i) => CalTask(u: 't$i', t: 'Task $i', tm: '23:00'),
      );
      final cal = {
        '2026-11': CalState(d: {'6': tasks}),
      };
      final cfg = PlannerConfig(
        ntf: true,
        cats: [
          CategoryGroup(
            n: 'যোহর',
            tm: '13:00',
            ntf: true,
            h: [Habit(id: 'h1', n: 'তিলাওয়াত', tm: '14:00', ntf: true)],
          ),
        ],
        reminders: [
          ZikrReminder(
            id: 'r1',
            title: 'ইস্তিগফার',
            enabled: true,
            intervalMin: 360,
            stopFrom: null,
            stopTo: null,
          ),
        ],
      );

      final res = await service.syncScheduledTasks(
        enabled: true,
        config: cfg,
        calendar: cal,
        nowOverride: now,
      );

      final ids = backend.scheduled.map((s) => s.id).toList();
      expect(ids.where((id) => id >= 100 && id <= 199).length, 100);
      expect(ids.where((id) => id >= 300 && id <= 349).length, 1);
      expect(ids.where((id) => id >= 1000 && id <= 1149), isNotEmpty);
      expect(
        nativeReminders.any((r) => (r['title'] as String).contains('ইস্তিগফার')),
        isTrue,
      );
      expect(ids.toSet().length, ids.length);
      expect(res.scheduledCount, ids.length);
    });

    test('records error when scheduling throws', () async {
      final backend = _FakeNotificationBackend()..throwOnSchedule = true;
      final service = NotificationService(backend: backend);

      final res = await service.syncScheduledTasks(
        enabled: true,
        config: PlannerConfig(
          ntf: true,
          cats: [CategoryGroup(n: 'ফজর', tm: '05:00', ntf: true, h: [])],
          reminders: [],
        ),
        calendar: {},
        nowOverride: DateTime(2026, 12, 5, 4, 0),
      );

      expect(res.failedCount, 1);
      expect(res.isExactAndComplete, isFalse);
      expect(res.errors, isNotEmpty);
    });

    test('scheduleDebugNotification schedules 1 minute ahead and exposes pending', () async {
      final backend = _FakeNotificationBackend();
      final service = NotificationService(backend: backend);
      final now = DateTime(2026, 12, 5, 15, 0);

      final res = await service.scheduleDebugNotification(
        delay: const Duration(minutes: 1),
        nowOverride: now,
      );
      final pending = await service.getPendingNotifications();

      expect(res.isExactAndComplete, isTrue);
      expect(pending.length, 1);
      expect(pending.single.id, 9000);
      expect(
        backend.scheduled.single.scheduledDate.difference(tz.TZDateTime.from(now, tz.local)),
        const Duration(minutes: 1),
      );
    });

    test('configures device timezone with DST support', () {
      final backend = _FakeNotificationBackend();
      final service = NotificationService(backend: backend);

      service.configureLocalTimezone(ianaId: 'America/New_York');
      final winter = tz.TZDateTime(tz.local, 2026, 1, 15, 12, 0);
      final summer = tz.TZDateTime(tz.local, 2026, 7, 15, 12, 0);

      expect(tz.local.name, 'America/New_York');
      expect(winter.timeZoneOffset, const Duration(hours: -5));
      expect(summer.timeZoneOffset, const Duration(hours: -4));
    });
  });

  group('Quiet-hour calculation', () {
    test('handles overnight quiet range', () {
      expect(
        NotificationService.isInQuietRange(DateTime(2026, 12, 5, 22, 0), '22:00', '05:00'),
        isTrue,
      );
      expect(
        NotificationService.isInQuietRange(DateTime(2026, 12, 5, 2, 30), '22:00', '05:00'),
        isTrue,
      );
      expect(
        NotificationService.isInQuietRange(DateTime(2026, 12, 5, 5, 0), '22:00', '05:00'),
        isFalse,
      );
      expect(
        NotificationService.isInQuietRange(DateTime(2026, 12, 5, 14, 0), '22:00', '05:00'),
        isFalse,
      );
    });

    test('handles same-day and disabled quiet ranges', () {
      expect(
        NotificationService.isInQuietRange(DateTime(2026, 12, 5, 13, 30), '13:00', '15:00'),
        isTrue,
      );
      expect(
        NotificationService.isInQuietRange(DateTime(2026, 12, 5, 15, 0), '13:00', '15:00'),
        isFalse,
      );
      expect(
        NotificationService.isInQuietRange(DateTime(2026, 12, 5, 12, 0), '12:00', '12:00'),
        isFalse,
      );
      expect(
        NotificationService.isInQuietRange(DateTime(2026, 12, 5, 12, 0), null, null),
        isFalse,
      );
    });
  });

  group('PlannerRepository configuration-load rescheduling', () {
    test('waits until saved config finishes loading before syncing notifications', () async {
      final fs = _FakeFirestoreService();
      final backend = _FakeNotificationBackend();
      final ntf = NotificationService(backend: backend);
      final repo = PlannerRepository(firestore: fs, notifications: ntf);

      var updates = 0;
      repo.start('uid-1', () => updates++);

      // Calendar emits BEFORE config finishes loading -> must NOT sync default config.
      fs.calCtrl.add(_FakeQuerySnapshot());
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(backend.cancelAllCount, 0);

      // Saved config arrives with an active reminder -> NOW syncs with real config.
      final savedCfg = PlannerConfig(
        ntf: true,
        cats: [],
        reminders: [
          ZikrReminder(
            id: 'saved_r1',
            title: 'দরুদ রিমাইন্ডার',
            enabled: true,
            intervalMin: 180,
            stopFrom: null,
            stopTo: null,
          ),
        ],
      );
      fs.cfgCtrl.add(_FakeDocumentSnapshot(savedCfg.toJson()));
      await Future<void>.delayed(const Duration(milliseconds: 30));

      expect(backend.cancelAllCount, 1);
      expect(nativeReminders, isNotEmpty);
      expect(
        nativeReminders.any(
          (r) => (r['title'] as String).contains('দরুদ রিমাইন্ডার'),
        ),
        isTrue,
      );
      expect(updates, greaterThan(0));

      repo.stop();
      fs.dispose();
    });
  });

  group('Reminder sound preset filtering', () {
    test('filters preset sounds per reminder category', () {
      final darud = reminderSoundPresetsFor(
        reminderId: 'rem_darud',
        title: 'দরুদ রিমাইন্ডার',
      ).map((s) => s.id).toList();
      expect(darud, ['darud_ar', 'darud_bn', 'darud_swa', 'default', 'custom']);

      final istighfar = reminderSoundPresetsFor(
        reminderId: 'rem_istighfar',
        title: 'ইস্তিগফার রিমাইন্ডার',
      ).map((s) => s.id).toList();
      expect(istighfar, ['istigfar_ar', 'istigfar_ar2', 'default', 'custom']);

      final tasbih = reminderSoundPresetsFor(
        reminderId: 'rem_tasbih',
        title: 'তাসবীহ রিমাইন্ডার',
      ).map((s) => s.id).toList();
      expect(tasbih, [
        'subhanallah_ar',
        'alhamdulillah_ar',
        'allahu_akbar_ar',
        'lailaha_illallah_ar',
        'default',
        'custom',
      ]);
    });
  });
}
