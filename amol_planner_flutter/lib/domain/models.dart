import 'dart:math';

import 'constants.dart';

class Habit {
  Habit({
    required this.id,
    required this.n,
    List<int>? dw,
    this.mo,
    this.from,
    this.to,
    this.dates,
    this.tm,
    this.ntf,
  }) : dw = dw ?? [];

  final String id;
  String n;
  List<int> dw;
  List<int>? mo;
  String? from;
  String? to;
  List<String>? dates;
  String? tm;
  bool? ntf;

  factory Habit.fromJson(Map<String, dynamic> m) => Habit(
        id: (m['id'] ?? '').toString(),
        n: (m['n'] ?? '').toString(),
        dw: (m['dw'] as List?)?.map((e) => (e as num).toInt()).toList() ?? [],
        mo: (m['mo'] as List?)?.map((e) => (e as num).toInt()).toList(),
        from: m['from'] as String?,
        to: m['to'] as String?,
        dates: (m['dates'] as List?)?.map((e) => e.toString()).toList(),
        tm: m['tm'] as String?,
        ntf: m['ntf'] as bool?,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'n': n,
        'dw': dw,
        if (mo != null && mo!.isNotEmpty) 'mo': mo,
        if (from != null && from!.isNotEmpty) 'from': from,
        if (to != null && to!.isNotEmpty) 'to': to,
        if (dates != null && dates!.isNotEmpty) 'dates': dates,
        if (tm != null && tm!.isNotEmpty) 'tm': tm,
        if (ntf != null) 'ntf': ntf,
      };

  Habit clone() => Habit(
        id: id,
        n: n,
        dw: List<int>.from(dw),
        mo: mo == null ? null : List<int>.from(mo!),
        from: from,
        to: to,
        dates: dates == null ? null : List<String>.from(dates!),
        tm: tm,
        ntf: ntf,
      );
}

class CategoryGroup {
  CategoryGroup({required this.n, required this.h, this.tm, this.ntf});

  String n;
  List<Habit> h;
  String? tm;
  bool? ntf;

  factory CategoryGroup.fromJson(Map<String, dynamic> m) => CategoryGroup(
        n: (m['n'] ?? '').toString(),
        h: (m['h'] as List?)
                ?.map((e) => Habit.fromJson(Map<String, dynamic>.from(e as Map)))
                .toList() ??
            [],
        tm: m['tm'] as String?,
        ntf: m['ntf'] as bool?,
      );

  Map<String, dynamic> toJson() => {
        'n': n,
        'h': h.map((e) => e.toJson()).toList(),
        if (tm != null && tm!.isNotEmpty) 'tm': tm,
        if (ntf != null) 'ntf': ntf,
      };

  CategoryGroup clone() => CategoryGroup(
        n: n,
        h: h.map((e) => e.clone()).toList(),
        tm: tm,
        ntf: ntf,
      );
}

class ZikrReminder {
  ZikrReminder({
    required this.id,
    required this.title,
    this.enabled = false,
    this.intervalMin = 60,
    this.stopFrom = '22:00',
    this.stopTo = '05:00',
    this.sound = 'darud_ar',
    this.audioStream = 'notification',
    this.displayMode = 'panel',
    this.soundUri,
    this.soundName,
    this.startAt,
  });

  final String id;
  String title;
  bool enabled;
  int intervalMin;
  String? stopFrom;
  String? stopTo;
  /// Daily time (HH:mm) of the first reminder; later ones follow every
  /// [intervalMin]. When null the quiet-range end (or 00:00) is used.
  String? startAt;
  String sound;
  /// Content URI of a user-picked sound; used when [sound] == 'custom'.
  String? soundUri;
  String? soundName;
  /// 'notification' or 'ring'
  String audioStream;
  /// 'panel' or 'popup'
  String displayMode;

  factory ZikrReminder.fromJson(Map<String, dynamic> m) => ZikrReminder(
        id: (m['id'] ?? '').toString(),
        title: (m['title'] ?? '').toString(),
        enabled: m['enabled'] == true,
        intervalMin: ((m['intervalMin'] as num?)?.toInt() ?? 60).clamp(5, 720),
        stopFrom: m['stopFrom'] as String?,
        stopTo: m['stopTo'] as String?,
        sound: (m['sound']?.toString().isNotEmpty ?? false)
            ? m['sound'].toString()
            : 'darud_ar',
        audioStream: m['audioStream'] == 'ring' ? 'ring' : 'notification',
        displayMode: m['displayMode'] == 'popup' ? 'popup' : 'panel',
        soundUri: m['soundUri'] as String?,
        soundName: m['soundName'] as String?,
        startAt: m['startAt'] as String?,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'enabled': enabled,
        'intervalMin': intervalMin,
        if (stopFrom != null && stopFrom!.isNotEmpty) 'stopFrom': stopFrom,
        if (stopTo != null && stopTo!.isNotEmpty) 'stopTo': stopTo,
        'sound': sound,
        if (soundUri != null && soundUri!.isNotEmpty) 'soundUri': soundUri,
        if (soundName != null && soundName!.isNotEmpty) 'soundName': soundName,
        if (startAt != null && startAt!.isNotEmpty) 'startAt': startAt,
        'audioStream': audioStream,
        'displayMode': displayMode,
      };

  ZikrReminder clone() => ZikrReminder(
        soundUri: soundUri,
        soundName: soundName,
        startAt: startAt,
        id: id,
        title: title,
        enabled: enabled,
        intervalMin: intervalMin,
        stopFrom: stopFrom,
        stopTo: stopTo,
        sound: sound,
        audioStream: audioStream,
        displayMode: displayMode,
      );
}

class PlannerConfig {
  PlannerConfig({
    this.id = 0,
    this.ver = 2,
    this.ui3 = 1,
    this.title = 'মাসিক অভ্যাস ট্র্যাকার',
    this.ctitle = 'মাসিক ক্যালেন্ডার প্ল্যানার',
    this.theme = '#1f6f54',
    this.view = 'm',
    this.pg = 'd',
    this.startPg = 'd',
    this.ntf = true,
    this.dn = 1,
    this.ws = 6,
    List<CategoryGroup>? cats,
    List<ZikrReminder>? reminders,
  })  : cats = cats ?? buildDefaultCats(),
        reminders = reminders ?? buildDefaultReminders();

  int id;
  int ver;
  int ui3;
  String title;
  String ctitle;
  String theme;
  String view;
  String pg;
  String startPg;
  bool ntf;
  int dn;
  int ws;
  List<CategoryGroup> cats;
  List<ZikrReminder> reminders;

  /// The three built-in reminders can't be deleted: re-add any that are
  /// missing (e.g. removed by an older app version), keeping the user's own.
  static List<ZikrReminder> _withDefaultReminders(List<ZikrReminder> saved) {
    final have = saved.map((r) => r.id).toSet();
    final missing =
        buildDefaultReminders().where((d) => !have.contains(d.id)).toList();
    return [...missing, ...saved];
  }

  static List<ZikrReminder> buildDefaultReminders() => [
        ZikrReminder(
          id: 'rem_darud',
          title: 'দরুদ রিমাইন্ডার',
          enabled: false,
          intervalMin: 60,
          stopFrom: '22:00',
          stopTo: '05:00',
          sound: 'darud_ar',
        ),
        ZikrReminder(
          id: 'rem_istighfar',
          title: 'ইস্তিগফার রিমাইন্ডার',
          enabled: false,
          intervalMin: 60,
          stopFrom: '22:00',
          stopTo: '05:00',
          sound: 'istigfar_ar',
        ),
        ZikrReminder(
          id: 'rem_tasbih',
          title: 'তাসবীহ রিমাইন্ডার',
          enabled: false,
          intervalMin: 60,
          stopFrom: '22:00',
          stopTo: '05:00',
          sound: 'subhanallah_ar',
        ),
      ];

  static List<CategoryGroup> buildDefaultCats() {
    var i = 0;
    return defaultHabitGroups
        .map(
          (g) => CategoryGroup(
            n: g.name,
            h: g.habits.map((name) => Habit(id: 'd${++i}', n: name)).toList(),
          ),
        )
        .toList();
  }

  factory PlannerConfig.fromJson(Map<String, dynamic>? raw) {
    if (raw == null) return PlannerConfig();
    final def = PlannerConfig();
    const validPgs = {'d', 'h', 'c', 'b', 't', 'i', 's', 'm'};
    const validStart = {'d', 'h', 'c', 'b', 't', 'i', 's', 'm', 'last'};
    final pgRaw = raw['pg']?.toString() ?? def.pg;
    final spRaw = raw['startPg']?.toString() ?? def.startPg;
    return PlannerConfig(
      id: (raw['id'] as num?)?.toInt() ?? 0,
      ver: (raw['ver'] as num?)?.toInt() ?? 2,
      ui3: (raw['ui3'] as num?)?.toInt() ?? 1,
      title: (raw['title']?.toString().isNotEmpty ?? false)
          ? raw['title'].toString()
          : def.title,
      ctitle: (raw['ctitle']?.toString().isNotEmpty ?? false)
          ? raw['ctitle'].toString()
          : def.ctitle,
      theme: (raw['theme']?.toString().isNotEmpty ?? false)
          ? raw['theme'].toString()
          : def.theme,
      view: raw['view'] == 'y' ? 'y' : 'm',
      pg: validPgs.contains(pgRaw) ? pgRaw : 'd',
      startPg: validStart.contains(spRaw) ? spRaw : 'd',
      ntf: raw['ntf'] != false,
      dn: (raw['dn'] as num?)?.toInt() ?? 1,
      ws: (raw['ws'] as num?)?.toInt() ?? 6,
      cats: (raw['cats'] is List)
          ? (raw['cats'] as List)
              .map((e) =>
                  CategoryGroup.fromJson(Map<String, dynamic>.from(e as Map)))
              .toList()
          : def.cats,
      reminders: (raw['reminders'] is List)
          ? _withDefaultReminders(
              (raw['reminders'] as List)
                  .map((e) => ZikrReminder.fromJson(
                      Map<String, dynamic>.from(e as Map)))
                  .toList(),
            )
          : def.reminders,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'ver': ver,
        'ui3': ui3,
        'title': title,
        'ctitle': ctitle,
        'theme': theme,
        'view': view,
        'pg': pg,
        'startPg': startPg,
        'ntf': ntf,
        'dn': dn,
        'ws': ws,
        'cats': cats.map((e) => e.toJson()).toList(),
        'reminders': reminders.map((e) => e.toJson()).toList(),
      };
}

class TaskLine {
  TaskLine({required this.t, this.d = false});
  String t;
  bool d;

  factory TaskLine.fromJson(Map<String, dynamic> m) =>
      TaskLine(t: (m['t'] ?? '').toString(), d: m['d'] == true);

  Map<String, dynamic> toJson() => {'t': t, 'd': d};
}

class MonthState {
  MonthState({
    Map<String, List<int>>? c,
    List<TaskLine>? t,
    this.nt = '',
    this.nl,
    this.cats,
  })  : c = c ?? {},
        t = t ?? [];

  Map<String, List<int>> c;
  List<TaskLine> t;
  String nt;
  int? nl;
  List<CategoryGroup>? cats;

  factory MonthState.fromJson(Map<String, dynamic>? raw) {
    if (raw == null) return MonthState();
    final cMap = <String, List<int>>{};
    if (raw['c'] is Map) {
      (raw['c'] as Map).forEach((k, v) {
        if (v is List) {
          cMap[k.toString()] = v.map((e) => (e as num).toInt()).toList();
        }
      });
    }
    return MonthState(
      c: cMap,
      t: (raw['t'] as List?)
              ?.map(
                  (e) => TaskLine.fromJson(Map<String, dynamic>.from(e as Map)))
              .toList() ??
          [],
      nt: (raw['nt'] ?? '').toString(),
      nl: (raw['nl'] as num?)?.toInt(),
      cats: (raw['cats'] is List)
          ? (raw['cats'] as List)
              .map((e) =>
                  CategoryGroup.fromJson(Map<String, dynamic>.from(e as Map)))
              .toList()
          : null,
    );
  }

  Map<String, dynamic> toJson() => {
        'c': c,
        't': t.map((e) => e.toJson()).toList(),
        'nt': nt,
        if (nl != null) 'nl': nl,
        if (cats != null) 'cats': cats!.map((e) => e.toJson()).toList(),
      };
}

class CalTask {
  CalTask({
    required this.u,
    required this.t,
    this.d = false,
    this.tm,
    this.ntf,
  });

  final String u;
  String t;
  bool d;
  String? tm;
  bool? ntf;

  factory CalTask.fromJson(Map<String, dynamic> m) => CalTask(
        u: (m['u'] ?? '').toString(),
        t: (m['t'] ?? '').toString(),
        d: m['d'] == true,
        tm: m['tm'] as String?,
        ntf: m['ntf'] as bool?,
      );

  Map<String, dynamic> toJson() => {
        'u': u,
        't': t,
        'd': d,
        if (tm != null && tm!.isNotEmpty) 'tm': tm,
        if (ntf != null) 'ntf': ntf,
      };
}

class CalState {
  CalState({Map<String, List<CalTask>>? d, this.nt = ''}) : d = d ?? {};

  Map<String, List<CalTask>> d;
  String nt;

  factory CalState.fromJson(Map<String, dynamic>? raw) {
    if (raw == null) return CalState();
    final dMap = <String, List<CalTask>>{};
    if (raw['d'] is Map) {
      (raw['d'] as Map).forEach((k, v) {
        if (v is List) {
          dMap[k.toString()] = v
              .map((e) => CalTask.fromJson(Map<String, dynamic>.from(e as Map)))
              .toList();
        }
      });
    }
    return CalState(d: dMap, nt: (raw['nt'] ?? '').toString());
  }

  Map<String, dynamic> toJson() => {
        'd': d.map(
          (k, v) => MapEntry(k, v.map((e) => e.toJson()).toList()),
        ),
        'nt': nt,
      };
}

// ---- Date & Formatting Helpers (aligned with web app) ----

final _rng = Random();
String newUid() =>
    DateTime.now().millisecondsSinceEpoch.toRadixString(36) +
    _rng.nextInt(1679616).toRadixString(36);

/// Key used in Firestore habits/{YYYY-M} and calendar/{YYYY-M} (0-indexed month)
String monthKey(int y, int m0) => '$y-$m0';

String isoDate(int y, int m0, int d) =>
    '$y-${(m0 + 1).toString().padLeft(2, '0')}-${d.toString().padLeft(2, '0')}';

String formatIso(DateTime dt) => isoDate(dt.year, dt.month - 1, dt.day);

int daysInMonth(int y, int m0) => DateTime(y, m0 + 2, 0).day;

/// 0=Sun .. 6=Sat (matches JS Date.getDay())
int jsWeekday(DateTime dt) => dt.weekday % 7;

int firstDayWeekday(int y, int m0) => jsWeekday(DateTime(y, m0 + 1, 1));

bool isHabitScheduled(Habit b, int m0, int d, int y) {
  final t = isoDate(y, m0, d);
  if (b.dates != null && b.dates!.isNotEmpty) return b.dates!.contains(t);
  final wd = jsWeekday(DateTime(y, m0 + 1, d));
  if (b.dw.isNotEmpty && !b.dw.contains(wd)) return false;
  if (b.mo != null && b.mo!.isNotEmpty && !b.mo!.contains(m0)) return false;
  if (b.from != null && b.from!.isNotEmpty && t.compareTo(b.from!) < 0) {
    return false;
  }
  if (b.to != null && b.to!.isNotEmpty && t.compareTo(b.to!) > 0) return false;
  return true;
}

bool isHabitVisibleInMonth(Habit b, int y, int m0) {
  final n = daysInMonth(y, m0);
  for (var d = 1; d <= n; d++) {
    if (isHabitScheduled(b, m0, d, y)) return true;
  }
  return false;
}

String toBnDigits(Object input) {
  const bn = ['০', '১', '২', '৩', '৪', '৫', '৬', '৭', '৮', '৯'];
  return input.toString().replaceAllMapped(
        RegExp(r'\d'),
        (m) => bn[int.parse(m.group(0)!)],
      );
}

String formatTimeBn(String? tm) {
  if (tm == null || !RegExp(r'^\d{2}:\d{2}$').hasMatch(tm)) return '';
  final parts = tm.split(':').map(int.parse).toList();
  final hh = parts[0];
  final mm = parts[1];
  final ap = hh >= 12 ? 'PM' : 'AM';
  final h12 = hh % 12 == 0 ? 12 : hh % 12;
  return '${toBnDigits(h12)}:${toBnDigits(mm.toString().padLeft(2, '0'))} $ap';
}

List<CalTask> sortCalTasks(List<CalTask> tasks) {
  final copy = List<CalTask>.from(tasks);
  copy.sort((a, b) {
    final at = a.tm ?? '';
    final bt = b.tm ?? '';
    if (at.isNotEmpty && bt.isNotEmpty) return at.compareTo(bt);
    if (at.isNotEmpty) return -1;
    if (bt.isNotEmpty) return 1;
    return 0;
  });
  return copy;
}

String greetingBn() {
  final h = DateTime.now().hour;
  if (h < 4) return 'শুভ রাত্রি';
  if (h < 12) return 'শুভ সকাল';
  if (h < 15) return 'শুভ দুপুর';
  if (h < 18) return 'শুভ বিকাল';
  return 'শুভ সন্ধ্যা';
}

/// Port of web app's `matchDates`: returns list of (year, month0, day) matching schedule.
List<({int y, int m0, int d})> matchScheduleDates({
  required List<int> dw,
  required List<int> mo,
  String? from,
  String? to,
  List<String>? dates,
  required int year,
}) {
  final out = <({int y, int m0, int d})>[];
  if (dates != null && dates.isNotEmpty) {
    for (final t in dates) {
      final p = t.split('-').map(int.tryParse).toList();
      if (p.length == 3 && p[0] != null && p[1] != null && p[2] != null) {
        out.add((y: p[0]!, m0: p[1]! - 1, d: p[2]!));
      }
    }
    return out;
  }
  final start = DateTime.tryParse((from != null && from.isNotEmpty) ? from : '$year-01-01') ??
      DateTime(year, 1, 1);
  final end = DateTime.tryParse((to != null && to.isNotEmpty) ? to : '$year-12-31') ??
      DateTime(year, 12, 31);
  final dummy = Habit(id: '', n: '', dw: dw, mo: mo, from: from, to: to);
  var cur = DateTime(start.year, start.month, start.day);
  var guard = 0;
  while (!cur.isAfter(end) && guard < 1500) {
    guard++;
    if (isHabitScheduled(dummy, cur.month - 1, cur.day, cur.year)) {
      out.add((y: cur.year, m0: cur.month - 1, d: cur.day));
    }
    cur = cur.add(const Duration(days: 1));
  }
  return out;
}
