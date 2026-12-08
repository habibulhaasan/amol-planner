import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

import '../../data/repositories/planner_repository.dart';
import '../../data/services/auth_service.dart';
import '../../data/services/firestore_service.dart';
import '../../data/services/notification_service.dart';
import '../../domain/constants.dart';
import '../../domain/models.dart';

class PlannerViewModel extends ChangeNotifier {
  PlannerViewModel({
    required AuthService authService,
    required PlannerRepository repository,
    required NotificationService notifications,
  })  : _auth = authService,
        _repo = repository,
        _ntf = notifications {
    _init();
  }

  final AuthService _auth;
  final PlannerRepository _repo;
  final NotificationService _ntf;

  User? user;
  bool authLoading = true;
  bool online = true;
  ThemeMode themeMode = ThemeMode.system;

  // 5-tab navigation index: 0=d, 1=h, 2=c, 3=t, 4=m
  int tabIndex = 0;
  DateTime selectedDaily = DateTime.now();
  int viewYear = DateTime.now().year;
  int viewMonth0 = DateTime.now().month - 1;
  bool _appliedStartPage = false;

  StreamSubscription<User?>? _authSub;
  bool _hadUser = false;
  StreamSubscription<List<ConnectivityResult>>? _connSub;

  PlannerConfig get cfg => _repo.config;
  bool get ready => _repo.ready;
  bool get hasPendingWrites => _repo.hasPendingWrites;
  String? get error => _repo.error;
  PersistenceStatus get persistenceStatus => _repo.persistenceStatus;
  NotificationSyncResult? get notificationSync => _repo.lastNotificationSync;
  Map<String, CalState> get allCalendar => _repo.calendar;
  Map<String, MonthState> get allMonths => _repo.months;

  void _init() {
    _connSub = Connectivity().onConnectivityChanged.listen((res) {
      final isOnline = res.any((r) => r != ConnectivityResult.none);
      if (online != isOnline) {
        online = isOnline;
        if (isOnline) {
          _repo.retryPendingWrites();
        }
        notifyListeners();
      }
    });

    _authSub = _auth.authStateChanges().listen((u) {
      user = u;
      authLoading = false;
      if (u == null) {
        _appliedStartPage = false;
        _repo.stop();
        // A user was signed in and now isn't (sign-out, deleted account,
        // revoked session): drop all of their alarms from this device.
        if (_hadUser) unawaited(_ntf.clearAll());
        _hadUser = false;
        notifyListeners();
      } else {
        _hadUser = true;
        _repo.start(u.uid, () {
          if (_repo.ready && !_appliedStartPage) {
            _appliedStartPage = true;
            _applyInitialTab();
          }
          notifyListeners();
        });
      }
      notifyListeners();
    });
  }

  void _applyInitialTab() {
    final target =
        cfg.startPg == 'last' ? cfg.pg : cfg.startPg;
    tabIndex = switch (target) {
      'h' => 1,
      'c' => 2,
      't' => 3,
      'm' => 4,
      _ => 0,
    };
  }

  void setTab(int idx) {
    tabIndex = idx.clamp(0, 4);
    const keys = ['d', 'h', 'c', 't', 'm'];
    final uid = user?.uid;
    if (uid != null) {
      _repo.updateConfig(uid, (c) => c.pg = keys[tabIndex]);
    }
    notifyListeners();
  }

  void setDailyDate(DateTime dt) {
    selectedDaily = DateTime(dt.year, dt.month, dt.day);
    notifyListeners();
  }

  void setYearMonth(int y, int m0) {
    viewYear = y;
    viewMonth0 = m0;
    notifyListeners();
  }

  void shiftMonth(int delta) {
    var m = viewMonth0 + delta;
    var y = viewYear;
    if (m < 0) {
      m = 11;
      y--;
    } else if (m > 11) {
      m = 0;
      y++;
    }
    viewYear = y;
    viewMonth0 = m;
    notifyListeners();
  }

  void toggleDark() {
    themeMode = themeMode == ThemeMode.dark ? ThemeMode.light : ThemeMode.dark;
    notifyListeners();
  }

  void setThemeMode(ThemeMode mode) {
    themeMode = mode;
    notifyListeners();
  }

  MonthState monthOf(int y, int m0) => _repo.monthOf(y, m0);
  CalState calOf(int y, int m0) => _repo.calOf(y, m0);
  List<CategoryGroup> catsOf(int y, int m0) => _repo.catsOf(y, m0);

  void toggleHabit(int y, int m0, String habitId, int day, bool on) {
    final uid = user?.uid;
    if (uid == null) return;
    _repo.updateMonth(uid, y, m0, (s) {
      final list = List<int>.from(s.c[habitId] ?? []);
      if (on) {
        if (!list.contains(day)) list.add(day);
      } else {
        list.remove(day);
      }
      s.c[habitId] = list;
    });
    notifyListeners();
  }

  void addHabit(
    String catName,
    String habitName, {
    List<int> dw = const [],
    List<int>? mo,
    String? from,
    String? to,
    List<String>? dates,
    String? tm,
    bool? ntf,
  }) {
    final uid = user?.uid;
    final cn = catName.trim();
    final hn = habitName.trim();
    if (uid == null || cn.isEmpty || hn.isEmpty) return;
    _repo.updateConfig(uid, (c) {
      c.id += 1;
      final id = 'h${c.id}';
      final cat = c.cats.firstWhere(
        (g) => g.n == cn,
        orElse: () {
          final created = CategoryGroup(n: cn, h: []);
          c.cats.add(created);
          return created;
        },
      );
      cat.h.add(
        Habit(
          id: id,
          n: hn,
          dw: List<int>.from(dw),
          mo: (mo != null && mo.isNotEmpty) ? List<int>.from(mo) : null,
          from: (from != null && from.isNotEmpty) ? from : null,
          to: (to != null && to.isNotEmpty) ? to : null,
          dates: (dates != null && dates.isNotEmpty)
              ? List<String>.from(dates)
              : null,
          tm: (tm != null && tm.isNotEmpty) ? tm : null,
          ntf: ntf,
        ),
      );
    });
    notifyListeners();
  }

  void updateHabitNotification(
    String habitId, {
    bool? ntf,
    String? tm,
    bool clearTime = false,
  }) {
    final uid = user?.uid;
    if (uid == null) return;
    _repo.updateConfig(uid, (c) {
      for (final cat in c.cats) {
        for (final h in cat.h) {
          if (h.id == habitId) {
            if (ntf != null) h.ntf = ntf;
            if (clearTime) {
              h.tm = null;
              h.ntf = false;
            } else if (tm != null) {
              h.tm = tm.isEmpty ? null : tm;
            }
          }
        }
      }
    });
    notifyListeners();
  }

  void deleteHabit(String habitId) {
    final uid = user?.uid;
    if (uid == null) return;
    _repo.updateConfig(uid, (c) {
      for (final cat in c.cats) {
        cat.h.removeWhere((h) => h.id == habitId);
      }
    });
    notifyListeners();
  }

  void addCategory(String name) {
    final uid = user?.uid;
    final clean = name.trim();
    if (uid == null || clean.isEmpty) return;
    _repo.updateConfig(uid, (c) {
      if (!c.cats.any((g) => g.n == clean)) {
        c.cats.add(CategoryGroup(n: clean, h: []));
      }
    });
    notifyListeners();
  }

  void renameCategory(int index, String newName) {
    final uid = user?.uid;
    final clean = newName.trim();
    if (uid == null || clean.isEmpty) return;
    _repo.updateConfig(uid, (c) {
      if (index >= 0 && index < c.cats.length) c.cats[index].n = clean;
    });
    notifyListeners();
  }

  void moveCategory(int index, int delta) {
    final uid = user?.uid;
    if (uid == null) return;
    _repo.updateConfig(uid, (c) {
      final target = index + delta;
      if (index < 0 || index >= c.cats.length || target < 0 || target >= c.cats.length) {
        return;
      }
      final tmp = c.cats[index];
      c.cats[index] = c.cats[target];
      c.cats[target] = tmp;
    });
    notifyListeners();
  }

  void deleteCategory(int index) {
    final uid = user?.uid;
    if (uid == null) return;
    _repo.updateConfig(uid, (c) {
      if (index >= 0 && index < c.cats.length) c.cats.removeAt(index);
    });
    notifyListeners();
  }

  void updateCategoryNotification(
    int index, {
    bool? ntf,
    String? tm,
    bool clearTime = false,
  }) {
    final uid = user?.uid;
    if (uid == null) return;
    _repo.updateConfig(uid, (c) {
      if (index < 0 || index >= c.cats.length) return;
      final cat = c.cats[index];
      if (ntf != null) cat.ntf = ntf;
      if (clearTime) {
        cat.tm = null;
        cat.ntf = false;
      } else if (tm != null) {
        cat.tm = tm.isEmpty ? null : tm;
      }
    });
    notifyListeners();
  }

  int addCalTasksScheduled({
    required List<String> names,
    required List<({int y, int m0, int d})> dates,
    String? tm,
    bool ntf = true,
  }) {
    final uid = user?.uid;
    if (uid == null || names.isEmpty || dates.isEmpty) return 0;
    final byMonth = <String, ({int y, int m0, List<int> days})>{};
    for (final dt in dates) {
      final key = monthKey(dt.y, dt.m0);
      final cur = byMonth.putIfAbsent(
        key,
        () => (y: dt.y, m0: dt.m0, days: <int>[]),
      );
      if (!cur.days.contains(dt.d)) cur.days.add(dt.d);
    }
    var added = 0;
    for (final entry in byMonth.values) {
      _repo.updateCal(uid, entry.y, entry.m0, (c) {
        for (final d in entry.days) {
          final list = c.d.putIfAbsent('$d', () => []);
          for (final nm in names) {
            if (!list.any((x) => x.t == nm && (x.tm ?? '') == (tm ?? ''))) {
              list.add(
                CalTask(
                  u: newUid(),
                  t: nm,
                  d: false,
                  tm: (tm != null && tm.isNotEmpty) ? tm : null,
                  ntf: (tm != null && tm.isNotEmpty) ? ntf : null,
                ),
              );
              added++;
            }
          }
        }
      });
    }
    notifyListeners();
    return added;
  }

  Future<bool> areNotificationsEnabled() => _ntf.areNotificationsEnabled();

  String exportBackupJson() => _repo.exportBackupJson();

  void importBackupJson(String rawJson) {
    final uid = user?.uid;
    if (uid == null) return;
    _repo.importBackupJson(uid, rawJson);
    notifyListeners();
  }

  void addCalTask(int y, int m0, int day, String text, {String? tm}) {
    final uid = user?.uid;
    final clean = text.trim();
    if (uid == null || clean.isEmpty) return;
    _repo.updateCal(uid, y, m0, (c) {
      final list = c.d.putIfAbsent('$day', () => []);
      list.add(
        CalTask(
          u: newUid(),
          t: clean,
          d: false,
          tm: (tm != null && tm.isNotEmpty) ? tm : null,
          ntf: (tm != null && tm.isNotEmpty) ? true : null,
        ),
      );
    });
    notifyListeners();
  }

  void toggleCalTask(int y, int m0, int day, String taskId, bool on) {
    final uid = user?.uid;
    if (uid == null) return;
    _repo.updateCal(uid, y, m0, (c) {
      final list = c.d['$day'];
      if (list == null) return;
      for (final t in list) {
        if (t.u == taskId) {
          t.d = on;
          break;
        }
      }
    });
    notifyListeners();
  }

  void updateCalTask(
    int y,
    int m0,
    int day,
    String taskId, {
    String? text,
    String? tm,
    bool clearTime = false,
  }) {
    final uid = user?.uid;
    if (uid == null) return;
    _repo.updateCal(uid, y, m0, (c) {
      final list = c.d['$day'];
      if (list == null) return;
      for (final t in list) {
        if (t.u == taskId) {
          if (text != null) t.t = text;
          if (clearTime) {
            t.tm = null;
            t.ntf = null;
          } else if (tm != null) {
            t.tm = tm.isEmpty ? null : tm;
            t.ntf = tm.isEmpty ? null : true;
          }
          break;
        }
      }
    });
    notifyListeners();
  }

  void deleteCalTask(int y, int m0, int day, String taskId) {
    final uid = user?.uid;
    if (uid == null) return;
    _repo.updateCal(uid, y, m0, (c) {
      final list = c.d['$day'];
      if (list == null) return;
      list.removeWhere((t) => t.u == taskId);
      if (list.isEmpty) c.d.remove('$day');
    });
    notifyListeners();
  }

  void updateConfig(void Function(PlannerConfig c) fn) {
    final uid = user?.uid;
    if (uid == null) return;
    _repo.updateConfig(uid, fn);
    notifyListeners();
  }

  void addReminder({
    required String title,
    int intervalMin = 60,
    String? stopFrom = '22:00',
    String? stopTo = '05:00',
    String sound = 'darud_ar',
    String audioStream = 'notification',
    String displayMode = 'panel',
    bool enabled = true,
    String? soundUri,
    String? soundName,
    String? startAt,
  }) {
    final uid = user?.uid;
    final clean = title.trim();
    if (uid == null || clean.isEmpty) return;
    _repo.updateConfig(uid, (c) {
      c.reminders.add(
        ZikrReminder(
          id: newUid(),
          title: clean,
          enabled: enabled,
          intervalMin: intervalMin.clamp(5, 720),
          stopFrom: stopFrom,
          stopTo: stopTo,
          sound: sound,
          audioStream: audioStream,
          displayMode: displayMode,
          soundUri: soundUri,
          soundName: soundName,
          startAt: startAt,
        ),
      );
    });
    notifyListeners();
  }

  void updateReminder(
    String id, {
    String? title,
    bool? enabled,
    int? intervalMin,
    String? stopFrom,
    String? stopTo,
    bool clearStopRange = false,
    String? sound,
    String? audioStream,
    String? displayMode,
    String? soundUri,
    String? soundName,
    String? startAt,
    bool clearStartAt = false,
  }) {
    final uid = user?.uid;
    if (uid == null) return;
    _repo.updateConfig(uid, (c) {
      for (final r in c.reminders) {
        if (r.id == id) {
          // The three built-in reminders keep their fixed names.
          if (title != null &&
              title.trim().isNotEmpty &&
              !isDefaultReminder(r.id)) {
            r.title = title.trim();
          }
          if (enabled != null) r.enabled = enabled;
          if (intervalMin != null) r.intervalMin = intervalMin.clamp(5, 720);
          if (clearStopRange) {
            r.stopFrom = null;
            r.stopTo = null;
          } else {
            if (stopFrom != null) r.stopFrom = stopFrom;
            if (stopTo != null) r.stopTo = stopTo;
          }
          if (sound != null) r.sound = sound;
          if (audioStream != null) r.audioStream = audioStream;
          if (displayMode != null) r.displayMode = displayMode;
          if (soundUri != null) r.soundUri = soundUri;
          if (soundName != null) r.soundName = soundName;
          if (clearStartAt) {
            r.startAt = null;
          } else if (startAt != null) {
            r.startAt = startAt;
          }
          break;
        }
      }
    });
    notifyListeners();
  }

  void deleteReminder(String id) {
    final uid = user?.uid;
    if (uid == null || isDefaultReminder(id)) return; // built-ins are permanent
    _repo.updateConfig(uid, (c) {
      c.reminders.removeWhere((r) => r.id == id);
    });
    notifyListeners();
  }

  Future<bool> requestNotificationPermission() async {
    final granted = await _ntf.requestNotificationPermission();
    if (granted) {
      await _repo.resyncNotifications();
      notifyListeners();
    }
    return granted;
  }

  Future<void> previewSound({
    required String soundId,
    String? soundUri,
    required String audioStream,
  }) =>
      _ntf.previewSound(
        soundId: soundId,
        soundUri: soundUri,
        audioStream: audioStream,
      );

  Future<ReminderHealth> reminderHealth() => _ntf.reminderHealth();

  Future<void> forceResyncNotifications() async {
    await _repo.resyncNotifications();
    notifyListeners();
  }

  Future<String?> importCustomSound(String path, String name) =>
      _ntf.importCustomSound(path, name);

  Future<bool> isIgnoringBatteryOptimizations() =>
      _ntf.isIgnoringBatteryOptimizations();

  Future<void> openBatteryOptimizationSettings() =>
      _ntf.openBatteryOptimizationSettings();

  Future<bool> canScheduleExactNotifications() =>
      _ntf.canScheduleExactNotifications();

  Future<bool> requestExactAlarmsPermission() async {
    final granted = await _ntf.requestExactAlarmsPermission();
    await _repo.resyncNotifications();
    notifyListeners();
    return granted;
  }

  Future<NotificationSyncResult?> resyncNotifications() async {
    final res = await _repo.resyncNotifications();
    notifyListeners();
    return res;
  }

  Future<NotificationSyncResult> scheduleDebugNotification({
    Duration delay = const Duration(minutes: 1),
    String soundId = 'darud_ar',
    String audioStream = 'notification',
    String displayMode = 'panel',
  }) =>
      _ntf.scheduleDebugNotification(
        delay: delay,
        soundId: soundId,
        audioStream: audioStream,
        displayMode: displayMode,
      );

  Future<List<PendingNotificationRequest>> getPendingNotifications() =>
      _ntf.getPendingNotifications();

  Future<void> testReminderNotification({
    required String title,
    required String soundId,
    String? soundUri,
    String audioStream = 'notification',
    String displayMode = 'panel',
  }) =>
      _ntf.testReminderNotification(
        title: title,
        soundId: soundId,
        soundUri: soundUri,
        audioStream: audioStream,
        displayMode: displayMode,
      );

  Future<void> signInEmail(String email, String pass) =>
      _auth.signInWithEmail(email, pass);

  Future<void> signUpEmail(String name, String email, String pass) async {
    await _auth.signUpWithEmail(name, email, pass);
    user = _auth.currentUser;
    notifyListeners();
  }

  Future<void> signInGuest() => _auth.signInAsGuest();

  Future<void> flushPending() => _repo.flushPending();

  void retryPendingWrites() => _repo.retryPendingWrites();

  Future<void> signOut() async {
    await _repo.flushPending();
    await _auth.signOut();
  }

  @override
  void dispose() {
    _authSub?.cancel();
    _connSub?.cancel();
    _repo.stop();
    super.dispose();
  }
}
