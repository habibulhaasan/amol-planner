import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../../data/repositories/planner_repository.dart';
import '../../data/services/auth_service.dart';
import '../../data/services/notification_service.dart';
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

  // Minimal 4-tab navigation index: 0=d, 1=h, 2=c, 3=t
  int tabIndex = 0;
  DateTime selectedDaily = DateTime.now();
  int viewYear = DateTime.now().year;
  int viewMonth0 = DateTime.now().month - 1;
  bool _appliedStartPage = false;

  StreamSubscription<User?>? _authSub;
  StreamSubscription<List<ConnectivityResult>>? _connSub;

  PlannerConfig get cfg => _repo.config;
  bool get ready => _repo.ready;
  bool get hasPendingWrites => _repo.hasPendingWrites;
  String? get error => _repo.error;
  Map<String, CalState> get allCalendar => _repo.calendar;

  void _init() {
    _connSub = Connectivity().onConnectivityChanged.listen((res) {
      final isOnline = res.any((r) => r != ConnectivityResult.none);
      if (online != isOnline) {
        online = isOnline;
        notifyListeners();
      }
    });

    _authSub = _auth.authStateChanges().listen((u) {
      user = u;
      authLoading = false;
      if (u == null) {
        _appliedStartPage = false;
        _repo.stop();
        notifyListeners();
      } else {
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
      _ => 0,
    };
  }

  void setTab(int idx) {
    tabIndex = idx.clamp(0, 3);
    const keys = ['d', 'h', 'c', 't'];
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

  void addHabit(String catName, String habitName) {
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
      cat.h.add(Habit(id: id, n: hn));
    });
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

  Future<bool> requestNotificationPermission() => _ntf.requestPermission();

  Future<void> signInEmail(String email, String pass) =>
      _auth.signInWithEmail(email, pass);

  Future<void> signUpEmail(String email, String pass) =>
      _auth.signUpWithEmail(email, pass);

  Future<void> signInGuest() => _auth.signInAsGuest();

  Future<void> signOut() => _auth.signOut();

  @override
  void dispose() {
    _authSub?.cancel();
    _connSub?.cancel();
    _repo.stop();
    super.dispose();
  }
}
