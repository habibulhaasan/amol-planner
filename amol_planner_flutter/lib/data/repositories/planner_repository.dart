import 'dart:async';
import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';

import '../../domain/models.dart';
import '../services/firestore_service.dart';
import '../services/notification_service.dart';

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

  final _subs = <StreamSubscription<dynamic>>[];
  final _pendingTimers = <String, Timer>{};
  final _dirty = <String>{};
  bool _gotCfg = false, _gotH = false, _gotC = false;
  void Function()? _onUpdate;

  void start(String uid, void Function() onUpdate) {
    stop();
    _onUpdate = onUpdate;
    _gotCfg = _gotH = _gotC = false;
    ready = false;
    error = null;

    void checkReady() {
      if (_gotCfg && _gotH && _gotC) {
        ready = true;
      }
      onUpdate();
    }

    _subs.add(
      _fs.watchConfig(uid).listen(
        (snap) {
          final meta = snap.metadata;
          if (snap.exists) {
            if (!_dirty.contains('cfg') && !meta.hasPendingWrites) {
              config = PlannerConfig.fromJson(snap.data());
            }
          } else if (!meta.isFromCache) {
            _queueSave(uid, 'cfg', 'config');
          }
          _gotCfg = true;
          _recomputePending(cfgPending: meta.hasPendingWrites);
          if (_gotCfg && _gotC) {
            unawaited(_syncNotifications());
          }
          checkReady();
        },
        onError: (e) {
          error = e.toString();
          _gotCfg = true;
          if (_gotCfg && _gotC) {
            unawaited(_syncNotifications());
          }
          checkReady();
        },
      ),
    );

    _subs.add(
      _fs.watchHabits(uid).listen(
        (snap) {
          for (final c in snap.docChanges) {
            final key = c.doc.id;
            if (_dirty.contains('h|$key') || c.doc.metadata.hasPendingWrites) {
              continue;
            }
            if (c.type == DocumentChangeType.removed) {
              months.remove(key);
            } else {
              months[key] = MonthState.fromJson(c.doc.data());
            }
          }
          _gotH = true;
          hasPendingWrites = snap.metadata.hasPendingWrites || _dirty.isNotEmpty;
          checkReady();
        },
        onError: (e) {
          error = e.toString();
          _gotH = true;
          checkReady();
        },
      ),
    );

    _subs.add(
      _fs.watchCalendar(uid).listen(
        (snap) {
          for (final c in snap.docChanges) {
            final key = c.doc.id;
            if (_dirty.contains('c|$key') || c.doc.metadata.hasPendingWrites) {
              continue;
            }
            if (c.type == DocumentChangeType.removed) {
              calendar.remove(key);
            } else {
              calendar[key] = CalState.fromJson(c.doc.data());
            }
          }
          _gotC = true;
          hasPendingWrites = snap.metadata.hasPendingWrites || _dirty.isNotEmpty;
          if (_gotCfg && _gotC) {
            unawaited(_syncNotifications());
          }
          checkReady();
        },
        onError: (e) {
          error = e.toString();
          _gotC = true;
          if (_gotCfg && _gotC) {
            unawaited(_syncNotifications());
          }
          checkReady();
        },
      ),
    );
  }

  void _recomputePending({bool cfgPending = false}) {
    hasPendingWrites = cfgPending || _dirty.isNotEmpty;
  }

  void stop() {
    _onUpdate = null;
    for (final s in _subs) {
      s.cancel();
    }
    _subs.clear();
    for (final t in _pendingTimers.values) {
      t.cancel();
    }
    _pendingTimers.clear();
    _dirty.clear();
    months.clear();
    calendar.clear();
    config = PlannerConfig();
    _gotCfg = _gotH = _gotC = false;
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
    fn(config);
    _queueSave(uid, 'cfg', 'config');
    _syncNotifications();
  }

  void updateMonth(
    String uid,
    int y,
    int m0,
    void Function(MonthState s) fn,
  ) {
    final key = monthKey(y, m0);
    final s = months.putIfAbsent(key, () => MonthState());
    fn(s);
    _queueSave(uid, 'h', key);
  }

  void updateCal(String uid, int y, int m0, void Function(CalState c) fn) {
    final key = monthKey(y, m0);
    final c = calendar.putIfAbsent(key, () => CalState());
    fn(c);
    _queueSave(uid, 'c', key);
    _syncNotifications();
  }

  Future<NotificationSyncResult?> resyncNotifications() => _syncNotifications();

  Future<NotificationSyncResult?> _syncNotifications() async {
    if (!_gotCfg) return null;
    final res = await _ntf.syncScheduledTasks(
      enabled: config.ntf,
      config: config,
      calendar: calendar,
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
    final decoded = jsonDecode(rawJson);
    if (decoded is! Map) throw const FormatException('Invalid backup JSON');
    final map = Map<String, dynamic>.from(decoded);
    if (map['config'] is Map) {
      config = PlannerConfig.fromJson(
        Map<String, dynamic>.from(map['config'] as Map),
      );
      _queueSave(uid, 'cfg', 'config');
    }
    if (map['habits'] is Map) {
      (map['habits'] as Map).forEach((k, v) {
        if (v is Map) {
          months[k.toString()] =
              MonthState.fromJson(Map<String, dynamic>.from(v));
          _queueSave(uid, 'h', k.toString());
        }
      });
    }
    if (map['calendar'] is Map) {
      (map['calendar'] as Map).forEach((k, v) {
        if (v is Map) {
          calendar[k.toString()] =
              CalState.fromJson(Map<String, dynamic>.from(v));
          _queueSave(uid, 'c', k.toString());
        }
      });
    }
    _syncNotifications();
  }

  void _queueSave(String uid, String kind, String key) {
    final id = kind == 'cfg' ? 'cfg' : '$kind|$key';
    _dirty.add(id);
    hasPendingWrites = true;
    _pendingTimers[id]?.cancel();
    _pendingTimers[id] = Timer(const Duration(milliseconds: 350), () async {
      _pendingTimers.remove(id);
      try {
        if (kind == 'cfg') {
          await _fs.saveConfig(uid, config.toJson());
        } else if (kind == 'h') {
          final data = months[key];
          if (data != null) await _fs.saveMonth(uid, key, data.toJson());
        } else {
          final data = calendar[key];
          if (data != null) await _fs.saveCalendar(uid, key, data.toJson());
        }
      } catch (e) {
        error = e.toString();
      } finally {
        if (!_pendingTimers.containsKey(id)) {
          _dirty.remove(id);
          hasPendingWrites = _dirty.isNotEmpty;
        }
      }
    });
  }
}
