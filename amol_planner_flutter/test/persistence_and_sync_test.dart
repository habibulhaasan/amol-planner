import 'dart:async';
import 'dart:convert';

import 'package:amol_planner/data/repositories/planner_repository.dart';
import 'package:amol_planner/data/services/firestore_service.dart';
import 'package:amol_planner/data/services/notification_service.dart';
import 'package:amol_planner/domain/models.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:timezone/timezone.dart' as tz;

class _RaceTestBackend implements NotificationBackend {
  int cancelAllCount = 0;
  int scheduleDelayMs = 10;
  final List<int> scheduledIds = [];
  final List<String?> scheduledBodies = [];

  @override
  Future<void> initialize() async {}

  @override
  Future<String?> getLocalTimezone() async => 'Asia/Dhaka';

  @override
  Future<bool> areNotificationsEnabled() async => true;

  @override
  Future<bool> requestNotificationsPermission() async => true;

  @override
  Future<bool> canScheduleExactNotifications() async => true;

  @override
  Future<bool> requestExactAlarmsPermission() async => true;

  @override
  Future<void> createNotificationChannel(
    AndroidNotificationChannel channel,
  ) async {}

  @override
  Future<void> cancelAll() async {
    cancelAllCount++;
    scheduledIds.clear();
    scheduledBodies.clear();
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
    if (scheduleDelayMs > 0) {
      await Future<void>.delayed(Duration(milliseconds: scheduleDelayMs));
    }
    scheduledIds.add(id);
    scheduledBodies.add(body);
  }

  @override
  Future<void> show({
    required int id,
    required String? title,
    required String? body,
    required NotificationDetails notificationDetails,
  }) async {}

  @override
  Future<List<PendingNotificationRequest>> pendingNotificationRequests() async =>
      scheduledIds
          .map((id) => PendingNotificationRequest(id, null, null, null))
          .toList();

  @override
  Future<void> playPresetSound(String soundId, String audioStream) async {}
}

class _FakeMeta implements SnapshotMetadata {
  _FakeMeta({this.hasPendingWrites = false});
  @override
  final bool hasPendingWrites;
  @override
  bool get isFromCache => false;
}

// ignore: subtype_of_sealed_class
class _FakeDocSnap implements DocumentSnapshot<Map<String, dynamic>> {
  _FakeDocSnap(this._data, {bool hasPendingWrites = false})
      : _meta = _FakeMeta(hasPendingWrites: hasPendingWrites);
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

class _FakeQuerySnap implements QuerySnapshot<Map<String, dynamic>> {
  _FakeQuerySnap({bool hasPendingWrites = false})
      : _meta = _FakeMeta(hasPendingWrites: hasPendingWrites);
  final SnapshotMetadata _meta;

  @override
  List<DocumentChange<Map<String, dynamic>>> get docChanges => const [];

  @override
  SnapshotMetadata get metadata => _meta;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _RecordingFirestore implements FirestoreService {
  @override
  PersistenceStatus persistenceStatus =
      const PersistenceStatus(enabled: true);

  final cfgCtrl =
      StreamController<DocumentSnapshot<Map<String, dynamic>>>.broadcast();
  final habitsCtrl =
      StreamController<QuerySnapshot<Map<String, dynamic>>>.broadcast();
  final calCtrl =
      StreamController<QuerySnapshot<Map<String, dynamic>>>.broadcast();

  final List<String> writtenConfigUids = [];
  final List<Map<String, dynamic>> writtenConfigs = [];
  final List<Map<String, dynamic>> writtenMonths = [];
  Completer<void>? nextConfigCompleter;
  Object? nextError;

  @override
  PersistenceStatus enableOfflinePersistence() => persistenceStatus;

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
  Future<void> saveConfig(String uid, Map<String, dynamic> data) async {
    writtenConfigUids.add(uid);
    writtenConfigs.add(data);
    if (nextError != null) {
      final err = nextError!;
      nextError = null;
      throw err;
    }
    if (nextConfigCompleter != null) {
      await nextConfigCompleter!.future;
    }
  }

  @override
  Future<void> saveMonth(
    String uid,
    String key,
    Map<String, dynamic> data,
  ) async {
    writtenMonths.add(data);
    if (nextError != null) {
      final err = nextError!;
      nextError = null;
      throw err;
    }
  }

  @override
  Future<void> saveCalendar(
    String uid,
    String key,
    Map<String, dynamic> data,
  ) async {}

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

  group('PlannerRepository offline persistence, retry & UID isolation', () {
    test('submits edits promptly without debounce loss on stop()', () async {
      final fs = _RecordingFirestore();
      final ntf = NotificationService(backend: _RaceTestBackend());
      final repo = PlannerRepository(firestore: fs, notifications: ntf);

      repo.start('user-A', () {});
      fs.cfgCtrl.add(_FakeDocSnap(PlannerConfig(title: 'Initial').toJson()));
      fs.habitsCtrl.add(_FakeQuerySnap());
      fs.calCtrl.add(_FakeQuerySnap());
      await Future<void>.delayed(const Duration(milliseconds: 10));

      // Edit and immediately call stop() — must already be submitted under user-A.
      repo.updateConfig('user-A', (c) => c.title = 'Edited Offline');
      repo.stop();
      await Future<void>.delayed(const Duration(milliseconds: 10));

      expect(fs.writtenConfigUids, ['user-A']);
      expect(fs.writtenConfigs.single['title'], 'Edited Offline');
      expect(repo.dirtyCount, 0);

      fs.dispose();
    });

    test('preserves dirty state on write failure, surfaces diagnostics, and retries without overwriting newer edits', () async {
      final fs = _RecordingFirestore();
      final ntf = NotificationService(backend: _RaceTestBackend());
      final repo = PlannerRepository(firestore: fs, notifications: ntf);

      repo.start('user-A', () {});
      fs.cfgCtrl.add(_FakeDocSnap(PlannerConfig(title: 'Server').toJson()));
      fs.habitsCtrl.add(_FakeQuerySnap());
      fs.calCtrl.add(_FakeQuerySnap());
      await Future<void>.delayed(const Duration(milliseconds: 10));

      fs.nextError = FirebaseException(
        plugin: 'cloud_firestore',
        code: 'permission-denied',
        message: 'Missing permissions',
      );

      repo.updateConfig('user-A', (c) => c.title = 'Local Unsynced');
      await Future<void>.delayed(const Duration(milliseconds: 10));

      // Dirty state must NOT be cleared on error, and diagnostics must be surfaced.
      expect(repo.dirtyCount, 1);
      expect(repo.hasPendingWrites, isTrue);
      expect(repo.error, contains('permission-denied'));

      // Remote snapshot arriving while dirty must NOT overwrite local pending edit.
      fs.cfgCtrl.add(_FakeDocSnap(PlannerConfig(title: 'Remote Stale').toJson()));
      await Future<void>.delayed(const Duration(milliseconds: 10));
      expect(repo.config.title, 'Local Unsynced');

      // Newer edit supersedes failed write, then retry/write succeeds.
      repo.updateConfig('user-A', (c) => c.title = 'Local Newer');
      await Future<void>.delayed(const Duration(milliseconds: 10));

      expect(repo.dirtyCount, 0);
      expect(repo.error, isNull);
      expect(repo.config.title, 'Local Newer');

      repo.stop();
      fs.dispose();
    });

    test('applies cached snapshots that still carry pending writes (offline cold start)', () async {
      final fs = _RecordingFirestore();
      final backend = _RaceTestBackend();
      final repo = PlannerRepository(
        firestore: fs,
        notifications: NotificationService(backend: backend),
      );

      repo.start('user-A', () {});
      // Edits made offline in a PREVIOUS session arrive as a snapshot with
      // pending writes. They must be loaded, not ignored.
      fs.cfgCtrl.add(
        _FakeDocSnap(
          PlannerConfig(title: 'Saved Offline').toJson(),
          hasPendingWrites: true,
        ),
      );
      fs.habitsCtrl.add(_FakeQuerySnap(hasPendingWrites: true));
      fs.calCtrl.add(_FakeQuerySnap(hasPendingWrites: true));
      await Future<void>.delayed(const Duration(milliseconds: 20));

      expect(repo.config.title, 'Saved Offline');
      expect(repo.ready, isTrue);

      repo.stop();
      fs.dispose();
    });

    test('a failed config load never cancels already-registered alarms', () async {
      final fs = _RecordingFirestore();
      final backend = _RaceTestBackend();
      final repo = PlannerRepository(
        firestore: fs,
        notifications: NotificationService(backend: backend),
      );

      repo.start('user-A', () {});
      fs.cfgCtrl.addError(Exception('boom'));
      fs.habitsCtrl.add(_FakeQuerySnap());
      fs.calCtrl.add(_FakeQuerySnap());
      await Future<void>.delayed(const Duration(milliseconds: 30));

      expect(backend.cancelAllCount, 0);

      repo.stop();
      fs.dispose();
    });

    test('isolates UID transitions so old user data never writes to new user', () async {
      final fs = _RecordingFirestore();
      final ntf = NotificationService(backend: _RaceTestBackend());
      final repo = PlannerRepository(firestore: fs, notifications: ntf);

      final inflight = Completer<void>();
      fs.nextConfigCompleter = inflight;

      repo.start('user-A', () {});
      fs.cfgCtrl.add(_FakeDocSnap(PlannerConfig(title: 'A-Init').toJson()));
      fs.habitsCtrl.add(_FakeQuerySnap());
      fs.calCtrl.add(_FakeQuerySnap());
      await Future<void>.delayed(const Duration(milliseconds: 10));

      repo.updateConfig('user-A', (c) => c.title = 'A-Edit');
      // Switch to user-B before user-A's in-flight write completes.
      repo.start('user-B', () {});
      // Attempting to mutate user-A after user-B is active must be ignored.
      repo.updateConfig('user-A', (c) => c.title = 'CrossUserLeak');

      inflight.complete();
      await Future<void>.delayed(const Duration(milliseconds: 10));

      expect(fs.writtenConfigUids, ['user-A']);
      expect(repo.config.title, isNot('A-Edit'));
      expect(repo.config.title, isNot('CrossUserLeak'));

      repo.stop();
      fs.dispose();
    });
  });

  group('NotificationService sync serialization & 72h horizon', () {
    test('coalesces concurrent syncScheduledTasks calls without cancelling mid-sync', () async {
      final backend = _RaceTestBackend()..scheduleDelayMs = 15;
      final service = NotificationService(backend: backend);
      final now = DateTime(2026, 12, 6, 10, 0);

      final cfg1 = PlannerConfig(
        ntf: true,
        cats: [CategoryGroup(n: 'ফজর', tm: '05:00', ntf: true, h: [])],
        reminders: [],
      );
      final cfg2 = PlannerConfig(
        ntf: true,
        cats: [
          CategoryGroup(n: 'ফজর', tm: '05:00', ntf: true, h: []),
          CategoryGroup(n: 'যোহর', tm: '13:00', ntf: true, h: []),
        ],
        reminders: [],
      );

      final f1 = service.syncScheduledTasks(
        enabled: true,
        config: cfg1,
        calendar: {},
        nowOverride: now,
      );
      final f2 = service.syncScheduledTasks(
        enabled: true,
        config: cfg2,
        calendar: {},
        nowOverride: now,
      );

      final results = await Future.wait([f1, f2]);
      // Second (coalesced) sync must finish cleanly with both categories scheduled.
      expect(results.last.scheduledCount, 2);
      expect(backend.scheduledIds, [300, 301]);
      expect(backend.cancelAllCount, 2);
    });

    test('schedules interval reminders across 72h horizon', () async {
      final backend = _RaceTestBackend()..scheduleDelayMs = 0;
      final service = NotificationService(backend: backend);
      final now = DateTime(2026, 12, 6, 8, 0);

      final cfg = PlannerConfig(
        ntf: true,
        cats: [],
        reminders: [
          ZikrReminder(
            id: 'r1',
            title: 'দরুদ রিমাইন্ডার',
            enabled: true,
            intervalMin: 180, // every 3 hours -> 23 slots in 72h (< 72h)
            stopFrom: null,
            stopTo: null,
          ),
        ],
      );

      final res = await service.syncScheduledTasks(
        enabled: true,
        config: cfg,
        calendar: {},
        nowOverride: now,
      );

      expect(res.isExactAndComplete, isTrue);
      expect(nativeReminders.length, 1);
      expect(nativeReminders.single['intervalMin'], 180);
      expect(
        (nativeReminders.single['title'] as String).contains('দরুদ রিমাইন্ডার'),
        isTrue,
      );
    });
  });
}
