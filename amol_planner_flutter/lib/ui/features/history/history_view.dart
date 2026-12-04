import 'package:flutter/material.dart';

import '../../../domain/constants.dart';
import '../../../domain/models.dart';
import '../../core/planner_vm.dart';

enum _HistoryOrder { todayFirst, newest, oldest }

class _TimelineDay {
  _TimelineDay({
    required this.y,
    required this.m0,
    required this.d,
    required this.dateIso,
    required this.w,
    required this.tasks,
  });

  final int y;
  final int m0;
  final int d;
  final String dateIso;
  final int w;
  final List<CalTask> tasks;
}

class HistoryView extends StatefulWidget {
  const HistoryView({super.key, required this.vm});

  final PlannerViewModel vm;

  @override
  State<HistoryView> createState() => _HistoryViewState();
}

class _HistoryViewState extends State<HistoryView> {
  String _query = '';
  String _status = 'all'; // all | pending | done
  _HistoryOrder _order = _HistoryOrder.todayFirst;

  @override
  Widget build(BuildContext context) {
    final vm = widget.vm;
    final cs = Theme.of(context).colorScheme;
    final now = DateTime.now();
    final todayIso = formatIso(now);
    final yesterdayIso = formatIso(now.subtract(const Duration(days: 1)));
    final tomorrowIso = formatIso(now.add(const Duration(days: 1)));

    final days = <_TimelineDay>[];
    var totalAll = 0;
    var doneAll = 0;
    final q = _query.trim().toLowerCase();

    for (final entry in vm.allCalendar.entries) {
      final parts = entry.key.split('-');
      if (parts.length != 2) continue;
      final y = int.tryParse(parts[0]);
      final m0 = int.tryParse(parts[1]);
      if (y == null || m0 == null || m0 < 0 || m0 > 11) continue;

      for (final dEntry in entry.value.d.entries) {
        final d = int.tryParse(dEntry.key);
        if (d == null || d < 1 || d > 31) continue;
        final nonEmpty =
            dEntry.value.where((t) => t.t.trim().isNotEmpty).toList();
        if (nonEmpty.isEmpty) continue;
        totalAll += nonEmpty.length;
        doneAll += nonEmpty.where((t) => t.d).length;

        final matched = nonEmpty.where((t) {
          if (_status == 'pending' && t.d) return false;
          if (_status == 'done' && !t.d) return false;
          if (q.isNotEmpty && !t.t.toLowerCase().contains(q)) return false;
          return true;
        }).toList();
        if (matched.isEmpty) continue;

        days.add(
          _TimelineDay(
            y: y,
            m0: m0,
            d: d,
            dateIso: isoDate(y, m0, d),
            w: jsWeekday(DateTime(y, m0 + 1, d)),
            tasks: sortCalTasks(matched),
          ),
        );
      }
    }

    days.sort((a, b) {
      if (_order == _HistoryOrder.newest) {
        return b.dateIso.compareTo(a.dateIso);
      }
      if (_order == _HistoryOrder.oldest) {
        return a.dateIso.compareTo(b.dateIso);
      }
      int rank(String d) => d == todayIso ? 0 : (d.compareTo(todayIso) > 0 ? 1 : 2);
      final ra = rank(a.dateIso);
      final rb = rank(b.dateIso);
      if (ra != rb) return ra - rb;
      return ra == 1
          ? a.dateIso.compareTo(b.dateIso)
          : b.dateIso.compareTo(a.dateIso);
    });

    String? relLabel(String iso) {
      if (iso == todayIso) return 'আজ';
      if (iso == yesterdayIso) return 'গতকাল';
      if (iso == tomorrowIso) return 'আগামীকাল';
      return null;
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 88),
      children: [
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [cs.primary, cs.primary.withValues(alpha: 0.78)],
            ),
            borderRadius: BorderRadius.circular(18),
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'টাইমলাইন',
                      style: TextStyle(
                        color: cs.onPrimary.withValues(alpha: 0.85),
                        fontSize: 12.5,
                      ),
                    ),
                    Text(
                      'ক্যালেন্ডার কাজের ইতিহাস',
                      style: TextStyle(
                        color: cs.onPrimary,
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      totalAll == 0
                          ? 'এখনো কোনো ক্যালেন্ডার কাজ নেই'
                          : 'মোট ${toBnDigits(totalAll)}টি কাজ · ${toBnDigits(doneAll)}টি সম্পন্ন',
                      style: TextStyle(
                        color: cs.onPrimary.withValues(alpha: 0.92),
                        fontSize: 13,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(Icons.history, color: cs.onPrimary, size: 32),
            ],
          ),
        ),
        const SizedBox(height: 12),
        TextField(
          decoration: const InputDecoration(
            hintText: 'কাজ খুঁজুন...',
            prefixIcon: Icon(Icons.search),
            isDense: true,
          ),
          onChanged: (v) => setState(() => _query = v),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: SegmentedButton<String>(
                segments: const [
                  ButtonSegment(value: 'all', label: Text('সব')),
                  ButtonSegment(value: 'pending', label: Text('বাকি')),
                  ButtonSegment(value: 'done', label: Text('সম্পন্ন')),
                ],
                selected: {_status},
                onSelectionChanged: (s) => setState(() => _status = s.first),
              ),
            ),
            const SizedBox(width: 8),
            ActionChip(
              avatar: const Icon(Icons.swap_vert, size: 17),
              label: Text(
                switch (_order) {
                  _HistoryOrder.todayFirst => 'আজ ও আসন্ন',
                  _HistoryOrder.newest => 'নতুন আগে',
                  _HistoryOrder.oldest => 'পুরোনো আগে',
                },
              ),
              onPressed: () => setState(() {
                _order = switch (_order) {
                  _HistoryOrder.todayFirst => _HistoryOrder.newest,
                  _HistoryOrder.newest => _HistoryOrder.oldest,
                  _HistoryOrder.oldest => _HistoryOrder.todayFirst,
                };
              }),
            ),
          ],
        ),
        const SizedBox(height: 12),
        if (days.isEmpty)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Center(
                child: Text(
                  totalAll == 0
                      ? 'ক্যালেন্ডারে কাজ যোগ করলে এখানে টাইমলাইন দেখাবে।'
                      : 'এই ফিল্টারে কোনো কাজ পাওয়া যায়নি।',
                  style: TextStyle(color: cs.onSurfaceVariant),
                ),
              ),
            ),
          )
        else
          for (final day in days)
            Builder(
              builder: (context) {
                final isToday = day.dateIso == todayIso;
                final rel = relLabel(day.dateIso);
                final allDone = day.tasks.every((t) => t.d);
                return IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      SizedBox(
                        width: 24,
                        child: Column(
                          children: [
                            const SizedBox(height: 14),
                            Container(
                              width: 12,
                              height: 12,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: (isToday || allDone)
                                    ? cs.primary
                                    : cs.surface,
                                border: Border.all(
                                  color: (isToday || allDone)
                                      ? cs.primary
                                      : cs.outline,
                                  width: 2.5,
                                ),
                              ),
                            ),
                            Expanded(
                              child: Container(
                                width: 2,
                                color: cs.outlineVariant,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.only(bottom: 12),
                          child: Card(
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16),
                              side: BorderSide(
                                color:
                                    isToday ? cs.primary : cs.outlineVariant,
                                width: isToday ? 1.5 : 1,
                              ),
                            ),
                            child: Padding(
                              padding: const EdgeInsets.all(12),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Expanded(
                                        child: Wrap(
                                          spacing: 6,
                                          crossAxisAlignment:
                                              WrapCrossAlignment.center,
                                          children: [
                                            Text(
                                              '${toBnDigits(day.d)} ${mb[day.m0]} ${toBnDigits(day.y)}',
                                              style: const TextStyle(
                                                fontWeight: FontWeight.w700,
                                                fontSize: 14.5,
                                              ),
                                            ),
                                            Text(
                                              df[day.w],
                                              style: TextStyle(
                                                fontSize: 12,
                                                color: cs.onSurfaceVariant,
                                              ),
                                            ),
                                            if (rel != null)
                                              Container(
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                  horizontal: 8,
                                                  vertical: 2,
                                                ),
                                                decoration: BoxDecoration(
                                                  color: isToday
                                                      ? cs.primary
                                                      : cs.surfaceContainerHighest,
                                                  borderRadius:
                                                      BorderRadius.circular(99),
                                                ),
                                                child: Text(
                                                  rel,
                                                  style: TextStyle(
                                                    fontSize: 11,
                                                    fontWeight: FontWeight.w600,
                                                    color: isToday
                                                        ? cs.onPrimary
                                                        : cs.onSurface,
                                                  ),
                                                ),
                                              ),
                                          ],
                                        ),
                                      ),
                                      TextButton(
                                        onPressed: () {
                                          vm.setDailyDate(
                                            DateTime(day.y, day.m0 + 1, day.d),
                                          );
                                          vm.setTab(0);
                                        },
                                        child: const Text('দৈনিক'),
                                      ),
                                    ],
                                  ),
                                  const Divider(height: 8),
                                  for (final t in day.tasks)
                                    Row(
                                      children: [
                                        Checkbox(
                                          value: t.d,
                                          onChanged: (v) => vm.toggleCalTask(
                                            day.y,
                                            day.m0,
                                            day.d,
                                            t.u,
                                            v ?? false,
                                          ),
                                        ),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                t.t,
                                                style: TextStyle(
                                                  fontSize: 14,
                                                  decoration: t.d
                                                      ? TextDecoration
                                                          .lineThrough
                                                      : null,
                                                  color: t.d
                                                      ? cs.onSurfaceVariant
                                                      : null,
                                                ),
                                              ),
                                              if (t.tm != null &&
                                                  t.tm!.isNotEmpty)
                                                Text(
                                                  formatTimeBn(t.tm),
                                                  style: TextStyle(
                                                    fontSize: 11.5,
                                                    fontWeight: FontWeight.w600,
                                                    color: cs.primary,
                                                  ),
                                                ),
                                            ],
                                          ),
                                        ),
                                        IconButton(
                                          icon: const Icon(Icons.close,
                                              size: 17),
                                          onPressed: () => vm.deleteCalTask(
                                            day.y,
                                            day.m0,
                                            day.d,
                                            t.u,
                                          ),
                                        ),
                                      ],
                                    ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
      ],
    );
  }
}
