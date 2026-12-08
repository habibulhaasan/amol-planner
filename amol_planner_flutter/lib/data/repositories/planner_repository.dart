import 'dart:async';
import 'dart:convert';
import 'dart:developer' as developer;
import 'dart:math' as math;

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';

import '../../domain/models.dart';
import '../services/firestore_service.dart';
import '../services/notification_service.dart';

class _PendingTarget {
  const _PendingTarget(this.uid, this.kind, this.key);
  final String uid;
  final String kind;
  final String key;
}

class PlannerRepository {
  PlannerRepository({
    required FirestoreService firestore,
    required NotificationService notifications,
  })  : _fs = firestore,
        _ntf = notifications;

  final FirestoreService _fs;
  final NotificationService _ntf;

  PlannerConfig config = PlannerConfig();
  final Map<String, MonthState> months = {};
  final Map<String, CalState> calendar = {};

  bool ready = false;
  bool hasPendingWrites = false;
  String? error;
  NotificationSyncResult? lastNotificationSync;

  PersistenceStatus get persistenceStatus => _fs.persistenceStatus;
  int get dirtyCount => _dirty.length;

  final _subs = <StreamSubscription<dynamic>>[];
  final _retryTimers = <String, Timer>{};
  final _retryTargets = <String, _PendingTarget>{};
  final _retryAttempts = <String, int>{};
  final _writeSeq = <String, int>{};
  final _dirty = <String>{};
  final _inFlight = <Future<void>>{};

  String? _activeUid;
  bool _gotCfg = false, _gotH = false, _gotC = false;

  /// True only once REAL user data (not the in-memory defaults) is known.
  /// Notifications are re-planned only when both are true, so a slow, failed
  /// or cache-miss load can never wipe alarms that are already registered.
  bool _cfgLoaded = false, _calLoaded = false;
  bool _cfgPending = false, _hPending = false, _cPending = false;
  void Function()? _onUpdate;

  void start(String uid, void Function() onUpdate) {
    stop();
    _activeUid = uid;
    _onUpdate = onUpdate;
    _gotCfg = _gotH = _gotC = false;
    _cfgLoaded = _calLoaded = false;
    _cfgPending = _hPending = _cPending = false;
    ready = false;
    error = null;

    void checkReady() {
      if (_activeUid != uid) return;
      if (_gotCfg && _gotH && _gotC) {
        ready = true;
      }
      onUpdate();
    }

    _subs.add(
      _fs.watchConfig(uid).listen(
        (snap) {
          if (_activeUid != uid) return;
          final meta = snap.metadata;
          if (snap.exists) {
            // A snapshot that still has pending writes is NOT stale: it is the
            // local cache including edits made offline (possibly in a previous
            // session). Skipping it left the app on defaults after a restart,
            // which then cancelled every alarm. Only skip while an edit from
            // THIS session is still in flight (_dirty).
            if (!_dirty.contains('cfg')) {
              config = PlannerConfig.fromJson(snap.data());
            }
            _cfgLoaded = true;
          } else if (!meta.isFromCache) {
            // Server confirmed there is no config yet: seed the defaults.
            _submitNow(uid, 'cfg', 'config');
            _cfgLoaded = true;
          }
          _gotCfg = true;
          _cfgPending = meta.hasPendingWrites;
          _recomputePending();
          if (_cfgLoaded && _calLoaded) {
            unawaited(_syncNotifications());
          }
          checkReady();
        },
        onError: (e, st) {
          if (_activeUid != uid) return;
          error = FirestoreService.describeError(e);
          developer.log('watchConfig error', name: 'PlannerRepository', error: e, stackTrace: st);
          // Do not plan notifications from defaults after a failed load.
          _gotCfg = true;
          checkReady();
        },
      ),
    );

    _subs.add(
      _fs.watchHabits(uid).listen(
        (snap) {
          if (_activeUid != uid) return;
          for (final c in snap.docChanges) {
            final key = c.doc.id;
            if (_dirty.contains('h|$key')) continue;
            if (c.type == DocumentChangeType.removed) {
              months.remove(key);
            } else {
              months[key] = MonthState.fromJson(c.doc.data());
            }
          }
          _gotH = true;
          _hPending = snap.metadata.hasPendingWrites;
          _recomputePending();
          checkReady();
        },
        onError: (e, st) {
          if (_activeUid != uid) return;
          error = FirestoreService.describeError(e);
          developer.log('watchHabits error', name: 'PlannerRepository', error: e, stackTrace: st);
          _gotH = true;
          checkReady();
        },
      ),
    );

    _subs.add(
      _fs.watchCalendar(uid).listen(
        (snap) {
          if (_activeUid != uid) return;
          for (final c in snap.docChanges) {
            final key = c.doc.id;
            if (_dirty.contains('c|$key')) continue;
            if (c.type == DocumentChangeType.removed) {
              calendar.remove(key);
            } else {
              calendar[key] = CalState.fromJson(c.doc.data());
            }
          }
          _gotC = true;
          _calLoaded = true;
          _cPending = snap.metadata.hasPendingWrites;
          _recomputePending();
          if (_cfgLoaded && _calLoaded) {
            unawaited(_syncNotifications());
          }
          checkReady();
        },
        onError: (e, st) {
          if (_activeUid != uid) return;
          error = FirestoreService.describeError(e);
          developer.log('watchCalendar error', name: 'PlannerRepository', error: e, stackTrace: st);
          _gotC = true;
          checkReady();
        },
      ),
    );
  }

  void _recomputePending() {
    hasPendingWrites = _cfgPending || _hPending || _cPending || _dirty.isNotEmpty;
  }

  /// Flushes any queued retry writes for the current user before tearing down.
  Future<void> flushPending() async {
    final ids = _retryTimers.keys.toList();
    for (final id in ids) {
      _retryTimers.remove(id)?.cancel();
      final target = _retryTargets[id];
      if (target != null && target.uid == _activeUid) {
        await _executeWrite(target.uid, target.kind, target.key);
      }
    }
    if (_inFlight.isNotEmpty) {
      // Offline, Firestore only completes a write once the server acknowledges
      // it, but the write is already safe in the persistent local queue.
      // Never block (e.g. sign-out) on the network.
      await Future.wait(_inFlight.toList())
          .timeout(const Duration(seconds: 3), onTimeout: () => <void>[]);
    }
  }

  void retryPendingWrites() {
    final uid = _activeUid;
    if (uid == null) return;
    final ids = _retryTargets.keys.toList();
    for (final id in ids) {
      _retryTimers.remove(id)?.cancel();
      final target = _retryTargets[id];
      if (target != null && target.uid == uid) {
        _retryAttempts[id] = 0;
        unawaited(_executeWrite(target.uid, target.kind, target.key));
      }
    }
  }

  void stop() {
    // Submit any scheduled retry writes immediately before clearing user state,
    // so Firestore's persistent offline queue captures them under the old UID.
    final pendingIds = _retryTimers.keys.toList();
    for (final id in pendingIds) {
      _retryTimers.remove(id)?.cancel();
      final target = _retryTargets.remove(id);
      if (target != null && target.uid == _activeUid) {
        unawaited(_executeWrite(target.uid, target.kind, target.key));
      }
    }
    _activeUid = null;
    _onUpdate = null;
    for (final s in _subs) {
      s.cancel();
    }
    _subs.clear();
    _retryTargets.clear();
    _retryAttempts.clear();
    _writeSeq.clear();
    _dirty.clear();
    months.clear();
    calendar.clear();
    config = PlannerConfig();
    _gotCfg = _gotH = _gotC = false;
    _cfgLoaded = _calLoaded = false;
    _cfgPending = _hPending = _cPending = false;
    hasPendingWrites = false;
    ready = false;
    lastNotificationSync = null;
  }

  MonthState monthOf(int y, int m0) =>
      months[monthKey(y, m0)] ?? MonthState();

  CalState calOf(int y, int m0) =>
      calendar[monthKey(y, m0)] ?? CalState();

  List<CategoryGroup> catsOf(int y, int m0) =>
      monthOf(y, m0).cats ?? config.cats;

  void updateConfig(String uid, void Function(PlannerConfig c) fn) {
    if (_activeUid != null && _activeUid != uid) return;
    fn(config);
    _cfgLoaded = true; // a deliberate local edit is authoritative
    _submitNow(uid, 'cfg', 'config');
    unawaited(_syncNotifications());
  }

  void updateMonth(
    String uid,
    int y,
    int m0,
    void Function(MonthState s) fn,
  ) {
    if (_activeUid != null && _activeUid != uid) return;
    final key = monthKey(y, m0);
    final s = months.putIfAbsent(key, () => MonthState());
    fn(s);
    _submitNow(uid, 'h', key);
  }

  void updateCal(String uid, int y, int m0, void Function(CalState c) fn) {
    if (_activeUid != null && _activeUid != uid) return;
    final key = monthKey(y, m0);
    final c = calendar.putIfAbsent(key, () => CalState());
    fn(c);
    _submitNow(uid, 'c', key);
    unawaited(_syncNotifications());
  }

  /// Forces a full re-registration of every alarm (app resume, permission
  /// changes, manual "resync").
  Future<NotificationSyncResult?> resyncNotifications() =>
      _syncNotifications(force: true);

  Future<NotificationSyncResult?> _syncNotifications({bool force = false}) async {
    if (!_cfgLoaded || !_calLoaded) return null;
    final res = await _ntf.syncScheduledTasks(
      enabled: config.ntf,
      config: config,
      calendar: calendar,
      uid: _activeUid ?? '',
      force: force,
    );
    lastNotificationSync = res;
    _onUpdate?.call();
    return res;
  }

  String exportBackupJson() {
    return const JsonEncoder.withIndent('  ').convert({
      'app': 'Amol Planner',
      'exportedAt': DateTime.now().toIso8601String(),
      'config': config.toJson(),
      'habits': months.map((k, v) => MapEntry(k, v.toJson())),
      'calendar': calendar.map((k, v) => MapEntry(k, v.toJson())),
    });
  }

  void importBackupJson(String uid, String rawJson) {
    if (_activeUid != null && _activeUid != uid) return;
    final decoded = jsonDecode(rawJson);
    if (decoded is! Map) throw const FormatException('Invalid backup JSON');
    final map = Map<String, dynamic>.from(decoded);
    if (map['config'] is Map) {
      config = PlannerConfig.fromJson(
        Map<String, dynamic>.from(map['config'] as Map),
      );
      _cfgLoaded = true;
      _submitNow(uid, 'cfg', 'config');
    }
    if (map['habits'] is Map) {
      (map['habits'] as Map).forEach((k, v) {
        if (v is Map) {
          months[k.toString()] =
              MonthState.fromJson(Map<String, dynamic>.from(v));
          _submitNow(uid, 'h', k.toString());
        }
      });
    }
    if (map['calendar'] is Map) {
      (map['calendar'] as Map).forEach((k, v) {
        if (v is Map) {
          calendar[k.toString()] =
              CalState.fromJson(Map<String, dynamic>.from(v));
          _submitNow(uid, 'c', k.toString());
        }
      });
    }
    unawaited(_syncNotifications());
  }

  void _submitNow(String uid, String kind, String key) {
    final id = kind == 'cfg' ? 'cfg' : '$kind|$key';
    _dirty.add(id);
    _writeSeq[id] = (_writeSeq[id] ?? 0) + 1;
    _retryTimers.remove(id)?.cancel();
    _retryTargets[id] = _PendingTarget(uid, kind, key);
    _retryAttempts[id] = 0;
    _recomputePending();
    unawaited(_executeWrite(uid, kind, key));
  }

  Future<void> _executeWrite(String uid, String kind, String key) {
    final id = kind == 'cfg' ? 'cfg' : '$kind|$key';
    final seq = _writeSeq[id] ?? 0;

    Map<String, dynamic>? payload;
    if (kind == 'cfg') {
      payload = config.toJson();
    } else if (kind == 'h') {
      payload = months[key]?.toJson();
    } else {
      payload = calendar[key]?.toJson();
    }
    if (payload == null) return Future.value();

    late final Future<void> op;
    op = () async {
      try {
        if (kind == 'cfg') {
          await _fs.saveConfig(uid, payload!);
        } else if (kind == 'h') {
          await _fs.saveMonth(uid, key, payload!);
        } else {
          await _fs.saveCalendar(uid, key, payload!);
        }

        // Only clear dirty/error if this user is still active and no newer edit
        // superseded this write while it was in flight.
        if (_activeUid == uid && _writeSeq[id] == seq) {
          _dirty.remove(id);
          _retryTargets.remove(id);
          _retryAttempts.remove(id);
          if (_dirty.isEmpty) error = null;
          _recomputePending();
          _onUpdate?.call();
        }
      } catch (e, st) {
        developer.log(
          'Firestore write failed for $id (uid=$uid)',
          name: 'PlannerRepository',
          level: 1000,
          error: e,
          stackTrace: st,
        );
        debugPrint('[PlannerRepository] Write failed ($id): $e');

        // Preserve dirty state and schedule retry if still the latest edit for active user.
        if (_activeUid == uid && _writeSeq[id] == seq) {
          error = FirestoreService.describeError(e);
          final attempt = (_retryAttempts[id] ?? 0) + 1;
          _retryAttempts[id] = attempt;
          _recomputePending();
          _onUpdate?.call();

          final delaySec = math.min(30, 3 * (1 << math.min(attempt - 1, 3)));
          _retryTimers[id]?.cancel();
          _retryTimers[id] = Timer(Duration(seconds: delaySec), () {
            _retryTimers.remove(id);
            if (_activeUid == uid && _writeSeq[id] == seq) {
              unawaited(_executeWrite(uid, kind, key));
            }
          });
        }
      } finally {
        _inFlight.remove(op);
      }
    }();

    _inFlight.add(op);
    return op;
  }
}
