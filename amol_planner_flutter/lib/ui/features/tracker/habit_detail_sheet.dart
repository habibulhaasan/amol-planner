import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../domain/constants.dart';
import '../../../domain/models.dart';
import '../../core/planner_vm.dart';

Future<void> showHabitDetailSheet(
  BuildContext context,
  PlannerViewModel vm,
  Habit habit,
  String catName,
) async {
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (ctx) => _HabitDetailSheet(
      vm: vm,
      habitId: habit.id,
      initialHabit: habit,
      catName: catName,
    ),
  );
}

class _HabitStats {
  const _HabitStats({
    required this.totalDone,
    required this.totalScheduled,
    required this.bestStreak,
    required this.currentStreak,
    required this.frequencyLabel,
    required this.recentPoints,
  });

  final int totalDone;
  final int totalScheduled;
  final int bestStreak;
  final int currentStreak;
  final String frequencyLabel;
  final List<_SpikePoint> recentPoints;
}

class _SpikePoint {
  const _SpikePoint({
    required this.date,
    required this.done,
    required this.score,
  });

  final DateTime date;
  final bool done;
  final double score;
}

class _HabitDetailSheet extends StatefulWidget {
  const _HabitDetailSheet({
    required this.vm,
    required this.habitId,
    required this.initialHabit,
    required this.catName,
  });

  final PlannerViewModel vm;
  final String habitId;
  final Habit initialHabit;
  final String catName;

  @override
  State<_HabitDetailSheet> createState() => _HabitDetailSheetState();
}

class _HabitDetailSheetState extends State<_HabitDetailSheet> {
  static const int _initialPage = 1200;
  late final PageController _pageCtrl;
  late final DateTime _baseMonth;
  int _pageOffset = 0;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _baseMonth = DateTime(now.year, now.month, 1); // always open on the current month
    _pageCtrl = PageController(initialPage: _initialPage);
  }

  @override
  void dispose() {
    _pageCtrl.dispose();
    super.dispose();
  }

  DateTime _monthForPage(int page) {
    final diff = page - _initialPage;
    return DateTime(_baseMonth.year, _baseMonth.month + diff, 1);
  }

  Habit? _findHabit(PlannerViewModel vm) {
    for (final c in vm.cfg.cats) {
      for (final b in c.h) {
        if (b.id == widget.habitId) return b;
      }
    }
    return null;
  }

  String _frequencyLabel(Habit h) {
    if (h.dates != null && h.dates!.isNotEmpty) {
      return 'নির্দিষ্ট তারিখ (${toBnDigits(h.dates!.length)})';
    }
    if ((h.from != null && h.from!.isNotEmpty) ||
        (h.to != null && h.to!.isNotEmpty)) {
      return 'তারিখ রেঞ্জ';
    }
    if (h.dw.isNotEmpty) {
      if (h.dw.length == 7) return 'প্রতিদিন';
      return 'সপ্তাহে ${toBnDigits(h.dw.length)} দিন';
    }
    return 'প্রতিদিন';
  }

  _HabitStats _computeStats(PlannerViewModel vm, Habit h) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);

    final doneDates = <DateTime>{};
    final allMonths = vm.allMonths;
    for (final entry in allMonths.entries) {
      final parts = entry.key.split('-');
      if (parts.length != 2) continue;
      final y = int.tryParse(parts[0]);
      final m0 = int.tryParse(parts[1]); // monthKey() is 0-indexed
      if (y == null || m0 == null) continue;
      final days = entry.value.c[h.id];
      if (days == null) continue;
      final dim = daysInMonth(y, m0);
      for (final d in days) {
        if (d >= 1 && d <= dim) {
          doneDates.add(DateTime(y, m0 + 1, d));
        }
      }
    }

    // Determine start boundary for streak/scheduled calculation.
    DateTime startDate = today.subtract(const Duration(days: 179));
    if (h.from != null && h.from!.isNotEmpty) {
      final parsed = DateTime.tryParse(h.from!);
      if (parsed != null) {
        startDate = DateTime(parsed.year, parsed.month, parsed.day);
      }
    } else if (doneDates.isNotEmpty) {
      var earliest = doneDates.first;
      for (final d in doneDates) {
        if (d.isBefore(earliest)) earliest = d;
      }
      if (earliest.isBefore(startDate)) startDate = earliest;
    }
    if (startDate.isAfter(today)) {
      startDate = today;
    }

    int bestStreak = 0;
    int running = 0;
    int scheduledCount = 0;

    var cur = startDate;
    while (!cur.isAfter(today)) {
      final m0 = cur.month - 1;
      if (isHabitScheduled(h, m0, cur.day, cur.year)) {
        scheduledCount++;
        if (doneDates.contains(cur)) {
          running++;
          if (running > bestStreak) bestStreak = running;
        } else {
          running = 0;
        }
      }
      cur = cur.add(const Duration(days: 1));
    }

    // Current streak walking backwards from today (if today isn't done yet, check yesterday).
    int currentStreak = 0;
    var walk = today;
    if (isHabitScheduled(h, walk.month - 1, walk.day, walk.year) &&
        !doneDates.contains(walk)) {
      walk = walk.subtract(const Duration(days: 1));
    }
    while (!walk.isBefore(startDate)) {
      if (isHabitScheduled(h, walk.month - 1, walk.day, walk.year)) {
        if (doneDates.contains(walk)) {
          currentStreak++;
        } else {
          break;
        }
      }
      walk = walk.subtract(const Duration(days: 1));
    }

    // Build last 30 scheduled days (or last 30 days) for spike-line chart.
    final points = <_SpikePoint>[];
    final windowStart = today.subtract(const Duration(days: 29));
    double ema = 0;
    for (int i = 0; i < 30; i++) {
      final d = windowStart.add(Duration(days: i));
      final scheduled = isHabitScheduled(h, d.month - 1, d.day, d.year);
      final done = doneDates.contains(d);
      if (scheduled) {
        ema = ema * 0.65 + (done ? 1.0 : 0.0) * 0.35;
      }
      points.add(_SpikePoint(date: d, done: done, score: ema));
    }

    return _HabitStats(
      totalDone: doneDates.length,
      totalScheduled: math.max(scheduledCount, doneDates.length),
      bestStreak: bestStreak,
      currentStreak: currentStreak,
      frequencyLabel: _frequencyLabel(h),
      recentPoints: points,
    );
  }

  Future<void> _pickReminderTime(
    BuildContext ctx,
    PlannerViewModel vm,
    Habit h,
  ) async {
    var initial = TimeOfDay.now();
    final cur = h.tm;
    if (cur != null && RegExp(r'^\d{2}:\d{2}$').hasMatch(cur)) {
      final p = cur.split(':').map(int.parse).toList();
      initial = TimeOfDay(hour: p[0], minute: p[1]);
    }
    final picked = await showTimePicker(context: ctx, initialTime: initial);
    if (picked == null) return;
    final tm =
        '${picked.hour.toString().padLeft(2, '0')}:${picked.minute.toString().padLeft(2, '0')}';
    vm.updateHabitNotification(h.id, ntf: true, tm: tm);
  }

  @override
  Widget build(BuildContext context) {
    final vm = widget.vm;
    return ListenableBuilder(
      listenable: vm,
      builder: (ctx, _) {
        final h = _findHabit(vm) ?? widget.initialHabit;
        final cs = Theme.of(ctx).colorScheme;
        final stats = _computeStats(vm, h);
        final pct = stats.totalScheduled > 0
            ? ((stats.totalDone / stats.totalScheduled) * 100)
                .clamp(0, 100)
                .round()
            : 0;
        final activeMonth = _monthForPage(_initialPage + _pageOffset);

        return DraggableScrollableSheet(
          expand: false,
          initialChildSize: 0.88,
          minChildSize: 0.55,
          maxChildSize: 0.96,
          builder: (ctx, scrollCtrl) {
            return Column(
              children: [
                const SizedBox(height: 8),
                Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: cs.outlineVariant,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 8, 8),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              h.n,
                              style: const TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '${widget.catName} • ${stats.frequencyLabel}',
                              style: TextStyle(
                                fontSize: 12,
                                color: cs.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        tooltip: 'রিমাইন্ডার',
                        icon: Icon(
                          h.ntf == true
                              ? Icons.notifications_active
                              : Icons.notifications_none,
                          color: h.ntf == true ? cs.primary : null,
                        ),
                        onPressed: () async {
                          if (h.ntf == true) {
                            vm.updateHabitNotification(h.id, clearTime: true);
                            return;
                          }
                          await _pickReminderTime(ctx, vm, h);
                        },
                      ),
                      IconButton(
                        tooltip: 'অভ্যাস মুছুন',
                        icon: Icon(Icons.delete_outline, color: cs.error),
                        onPressed: () {
                          vm.deleteHabit(h.id);
                          Navigator.pop(ctx);
                        },
                      ),
                      IconButton(
                        tooltip: 'বন্ধ করুন',
                        icon: const Icon(Icons.close),
                        onPressed: () => Navigator.pop(ctx),
                      ),
                    ],
                  ),
                ),
                const Divider(height: 1),
                Expanded(
                  child: ListView(
                    controller: scrollCtrl,
                    padding: const EdgeInsets.all(16),
                    children: [
                      InkWell(
                        borderRadius: BorderRadius.circular(10),
                        onTap: () => _pickReminderTime(ctx, vm, h),
                        child: Container(
                          margin: const EdgeInsets.only(bottom: 12),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            color: (h.ntf == true && h.tm != null)
                                ? cs.primaryContainer.withValues(alpha: 0.45)
                                : cs.surfaceContainerHighest,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Row(
                            children: [
                              Icon(
                                (h.ntf == true && h.tm != null)
                                    ? Icons.alarm
                                    : Icons.alarm_add_outlined,
                                size: 18,
                                color: cs.primary,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  (h.ntf == true && h.tm != null)
                                      ? 'রিমাইন্ডার: ${stats.frequencyLabel} • ${formatTimeBn(h.tm)}'
                                      : 'রিমাইন্ডার বন্ধ — সময় সেট করতে ট্যাপ করুন',
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w600,
                                    color: cs.onSurface,
                                  ),
                                ),
                              ),
                              Icon(Icons.edit_outlined,
                                  size: 16, color: cs.onSurfaceVariant),
                              const SizedBox(width: 4),
                              Text(
                                (h.ntf == true && h.tm != null)
                                    ? 'সময় বদলান'
                                    : 'সেট করুন',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: cs.primary,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      // Stats grid (2x2)
                      Row(
                        children: [
                          Expanded(
                            child: _StatCard(
                              label: 'মোট সম্পন্ন দিন',
                              value: '${toBnDigits(stats.totalDone)} দিন',
                              icon: Icons.check_circle_outline,
                              color: cs.primary,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: _StatCard(
                              label: 'সর্বোচ্চ স্ট্রিক',
                              value: '${toBnDigits(stats.bestStreak)} দিন',
                              icon: Icons.local_fire_department_outlined,
                              color: Colors.orange.shade700,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: _StatCard(
                              label: 'বর্তমান স্ট্রিক',
                              value: '${toBnDigits(stats.currentStreak)} দিন',
                              icon: Icons.bolt_outlined,
                              color: Colors.teal.shade700,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: _StatCard(
                              label: 'ফ্রিকোয়েন্সি ও হার',
                              value:
                                  '${stats.frequencyLabel} (${toBnDigits(pct)}%)',
                              icon: Icons.repeat,
                              color: cs.secondary,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),

                      // Spike line & trend graph
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: cs.surfaceContainerLow,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: cs.outlineVariant),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                const Text(
                                  'স্পাইক লাইন ও প্রবণতা (শেষ ৩০ দিন)',
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                Text(
                                  'সবুজ ডট = সম্পন্ন',
                                  style: TextStyle(
                                    fontSize: 11,
                                    color: cs.onSurfaceVariant,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 12),
                            SizedBox(
                              height: 130,
                              width: double.infinity,
                              child: CustomPaint(
                                painter: _SpikeLinePainter(
                                  points: stats.recentPoints,
                                  primaryColor: cs.primary,
                                  gridColor: cs.outlineVariant,
                                  labelColor: cs.onSurfaceVariant,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),

                      // Swappable small calendar
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: cs.surfaceContainerLow,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: cs.outlineVariant),
                        ),
                        child: Column(
                          children: [
                            Row(
                              children: [
                                const Text(
                                  'মাসিক ক্যালেন্ডার',
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                const Spacer(),
                                IconButton(
                                  visualDensity: VisualDensity.compact,
                                  icon: const Icon(Icons.chevron_left),
                                  onPressed: () {
                                    _pageCtrl.previousPage(
                                      duration:
                                          const Duration(milliseconds: 220),
                                      curve: Curves.easeOut,
                                    );
                                  },
                                ),
                                Text(
                                  '${mb[activeMonth.month - 1]} ${toBnDigits(activeMonth.year)}',
                                  style: const TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                IconButton(
                                  visualDensity: VisualDensity.compact,
                                  icon: const Icon(Icons.chevron_right),
                                  onPressed: () {
                                    _pageCtrl.nextPage(
                                      duration:
                                          const Duration(milliseconds: 220),
                                      curve: Curves.easeOut,
                                    );
                                  },
                                ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            Row(
                              children: df
                                  .map(
                                    (d) => Expanded(
                                      child: Center(
                                        child: Text(
                                          d,
                                          style: TextStyle(
                                            fontSize: 11,
                                            fontWeight: FontWeight.w600,
                                            color: cs.onSurfaceVariant,
                                          ),
                                        ),
                                      ),
                                    ),
                                  )
                                  .toList(),
                            ),
                            const SizedBox(height: 6),
                            SizedBox(
                              height: 235,
                              child: PageView.builder(
                                controller: _pageCtrl,
                                onPageChanged: (page) {
                                  setState(() {
                                    _pageOffset = page - _initialPage;
                                  });
                                },
                                itemBuilder: (ctx, page) {
                                  final mDate = _monthForPage(page);
                                  return _MonthMiniGrid(
                                    vm: vm,
                                    habit: h,
                                    year: mDate.year,
                                    month0: mDate.month - 1,
                                  );
                                },
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            );
          },
        );
      },
    );
  }
}

class _StatCard extends StatelessWidget {
  const _StatCard({
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
  });

  final String label;
  final String value;
  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: cs.surfaceContainerLow,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: cs.outlineVariant),
      ),
      child: Row(
        children: [
          CircleAvatar(
            radius: 17,
            backgroundColor: color.withValues(alpha: 0.14),
            child: Icon(icon, size: 18, color: color),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 11,
                    color: cs.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  value,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _MonthMiniGrid extends StatelessWidget {
  const _MonthMiniGrid({
    required this.vm,
    required this.habit,
    required this.year,
    required this.month0,
  });

  final PlannerViewModel vm;
  final Habit habit;
  final int year;
  final int month0;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final ms = vm.monthOf(year, month0);
    final doneSet = (ms.c[habit.id] ?? const <int>[]).toSet();
    final dim = daysInMonth(year, month0);
    final firstWd = firstDayWeekday(year, month0);
    final now = DateTime.now();

    final cells = <Widget>[];
    for (int i = 0; i < firstWd; i++) {
      cells.add(const SizedBox.shrink());
    }
    for (int d = 1; d <= dim; d++) {
      final done = doneSet.contains(d);
      final scheduled = isHabitScheduled(habit, month0, d, year);
      final isToday =
          now.year == year && now.month - 1 == month0 && now.day == d;
      cells.add(
        InkWell(
          borderRadius: BorderRadius.circular(8),
          onTap: () => vm.toggleHabit(year, month0, habit.id, d, !done),
          child: Container(
            margin: const EdgeInsets.all(2),
            decoration: BoxDecoration(
              color: done
                  ? cs.primary
                  : scheduled
                      ? cs.surfaceContainerHighest.withValues(alpha: 0.45)
                      : Colors.transparent,
              borderRadius: BorderRadius.circular(8),
              border: isToday
                  ? Border.all(
                      color: done ? cs.onPrimary : cs.primary,
                      width: 1.5,
                    )
                  : null,
            ),
            child: Center(
              child: Text(
                toBnDigits(d),
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: done || isToday
                      ? FontWeight.w700
                      : FontWeight.w500,
                  color: done
                      ? cs.onPrimary
                      : scheduled
                          ? cs.onSurface
                          : cs.onSurfaceVariant.withValues(alpha: 0.5),
                ),
              ),
            ),
          ),
        ),
      );
    }

    return GridView.count(
      crossAxisCount: 7,
      physics: const NeverScrollableScrollPhysics(),
      childAspectRatio: 1.25,
      children: cells,
    );
  }
}

class _SpikeLinePainter extends CustomPainter {
  const _SpikeLinePainter({
    required this.points,
    required this.primaryColor,
    required this.gridColor,
    required this.labelColor,
  });

  final List<_SpikePoint> points;
  final Color primaryColor;
  final Color gridColor;
  final Color labelColor;

  @override
  void paint(Canvas canvas, Size size) {
    if (points.isEmpty) return;

    const bottomPad = 18.0;
    const topPad = 8.0;
    final chartH = math.max(10.0, size.height - bottomPad - topPad);
    final n = points.length;
    final stepX = n > 1 ? size.width / (n - 1) : size.width;

    // Grid lines (0%, 50%, 100%)
    final gridPaint = Paint()
      ..color = gridColor.withValues(alpha: 0.6)
      ..strokeWidth = 1;
    for (final frac in [0.0, 0.5, 1.0]) {
      final y = topPad + chartH * (1 - frac);
      canvas.drawLine(Offset(0, y), Offset(size.width, y), gridPaint);
    }

    // Vertical spike bars for completed days
    final spikePaint = Paint()
      ..color = primaryColor.withValues(alpha: 0.28)
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round;

    final trendPath = Path();
    final areaPath = Path();

    for (int i = 0; i < n; i++) {
      final p = points[i];
      final x = i * stepX;
      final trendY = topPad + chartH * (1 - p.score.clamp(0.0, 1.0));
      if (p.done) {
        final baseY = topPad + chartH;
        canvas.drawLine(
          Offset(x, baseY),
          Offset(x, topPad + chartH * 0.12),
          spikePaint,
        );
      }

      if (i == 0) {
        trendPath.moveTo(x, trendY);
        areaPath.moveTo(x, topPad + chartH);
        areaPath.lineTo(x, trendY);
      } else {
        trendPath.lineTo(x, trendY);
        areaPath.lineTo(x, trendY);
      }
    }
    areaPath.lineTo((n - 1) * stepX, topPad + chartH);
    areaPath.close();

    final areaPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          primaryColor.withValues(alpha: 0.25),
          primaryColor.withValues(alpha: 0.02),
        ],
      ).createShader(Rect.fromLTWH(0, topPad, size.width, chartH));
    canvas.drawPath(areaPath, areaPaint);

    final linePaint = Paint()
      ..color = primaryColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.2
      ..strokeJoin = StrokeJoin.round;
    canvas.drawPath(trendPath, linePaint);

    // Dots on spikes
    final doneDotPaint = Paint()..color = primaryColor;
    final missDotPaint = Paint()..color = gridColor;
    for (int i = 0; i < n; i++) {
      final p = points[i];
      final x = i * stepX;
      final y = p.done ? topPad + chartH * 0.12 : topPad + chartH;
      canvas.drawCircle(
        Offset(x, y),
        p.done ? 3.0 : 1.5,
        p.done ? doneDotPaint : missDotPaint,
      );
    }

    // X-axis start/mid/end date labels
    final labelIndexes = [0, n ~/ 2, n - 1];
    for (final idx in labelIndexes) {
      final d = points[idx].date;
      final tp = TextPainter(
        text: TextSpan(
          text: '${toBnDigits(d.day)}/${toBnDigits(d.month)}',
          style: TextStyle(fontSize: 9.5, color: labelColor),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      final x = (idx * stepX - tp.width / 2).clamp(0.0, size.width - tp.width);
      tp.paint(canvas, Offset(x, size.height - bottomPad + 4));
    }
  }

  @override
  bool shouldRepaint(covariant _SpikeLinePainter oldDelegate) => true;
}
