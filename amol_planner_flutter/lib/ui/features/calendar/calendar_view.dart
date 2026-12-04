import 'package:flutter/material.dart';

import '../../../domain/constants.dart';
import '../../../domain/models.dart';
import '../../core/planner_vm.dart';

class CalendarView extends StatefulWidget {
  const CalendarView({super.key, required this.vm});

  final PlannerViewModel vm;

  @override
  State<CalendarView> createState() => _CalendarViewState();
}

class _CalendarViewState extends State<CalendarView> {
  int _selectedDay = DateTime.now().day;
  bool _calendarExpanded = true;
  final _taskCtrl = TextEditingController();
  TimeOfDay? _pickedTime;

  @override
  void dispose() {
    _taskCtrl.dispose();
    super.dispose();
  }

  String _fmtPicked(TimeOfDay t) =>
      '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context) {
    final vm = widget.vm;
    final cs = Theme.of(context).colorScheme;
    final y = vm.viewYear;
    final m0 = vm.viewMonth0;
    final nDays = daysInMonth(y, m0);
    final day = _selectedDay.clamp(1, nDays);
    final ws = vm.cfg.ws;
    final off = (firstDayWeekday(y, m0) - ws + 7) % 7;
    final rows = ((off + nDays) / 7).ceil();
    final todayIso = formatIso(DateTime.now());
    final calState = vm.calOf(y, m0);
    final selectedTasks = sortCalTasks(calState.d['$day'] ?? []);

    return ListView(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 88),
      children: [
        // Month switcher + Collapse toggle
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
          decoration: BoxDecoration(
            color: cs.surface,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: cs.outlineVariant),
          ),
          child: Row(
            children: [
              IconButton(
                onPressed: () => vm.shiftMonth(-1),
                icon: const Icon(Icons.chevron_left),
                visualDensity: VisualDensity.compact,
              ),
              Expanded(
                child: Center(
                  child: Text(
                    '${mb[m0]} ${toBnDigits(y)}',
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
              IconButton(
                onPressed: () => vm.shiftMonth(1),
                icon: const Icon(Icons.chevron_right),
                visualDensity: VisualDensity.compact,
              ),
              TextButton.icon(
                style: TextButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                ),
                onPressed: () =>
                    setState(() => _calendarExpanded = !_calendarExpanded),
                icon: Icon(
                  _calendarExpanded
                      ? Icons.keyboard_arrow_up
                      : Icons.keyboard_arrow_down,
                  size: 18,
                ),
                label: Text(_calendarExpanded ? 'লুকান' : 'দেখান'),
              ),
            ],
          ),
        ),
        const SizedBox(height: 8),

        // Collapsible Web-style Calendar Grid
        AnimatedCrossFade(
          duration: const Duration(milliseconds: 220),
          crossFadeState: _calendarExpanded
              ? CrossFadeState.showFirst
              : CrossFadeState.showSecond,
          secondChild: const SizedBox.shrink(),
          firstChild: Card(
            margin: const EdgeInsets.only(bottom: 10),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: Column(
                children: [
                  Container(
                    color: cs.primary,
                    child: Row(
                      children: [
                        for (var k = 0; k < 7; k++)
                          Expanded(
                            child: Center(
                              child: Padding(
                                padding:
                                    const EdgeInsets.symmetric(vertical: 7),
                                child: Text(
                                  df[(ws + k) % 7],
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w700,
                                    color: cs.onPrimary,
                                  ),
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                  for (var r = 0; r < rows; r++)
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        for (var c = 0; c < 7; c++)
                          Expanded(
                            child: Builder(
                              builder: (context) {
                                final idx = r * 7 + c;
                                final d = idx - off + 1;
                                final wd = (ws + c) % 7;
                                final isFri = wd == 5;
                                if (d < 1 || d > nDays) {
                                  return Container(
                                    height: 66,
                                    decoration: BoxDecoration(
                                      color: cs.surfaceContainerHighest
                                          .withValues(alpha: 0.35),
                                      border: Border(
                                        right: BorderSide(
                                          color: cs.outlineVariant,
                                          width: 0.5,
                                        ),
                                        bottom: BorderSide(
                                          color: cs.outlineVariant,
                                          width: 0.5,
                                        ),
                                      ),
                                    ),
                                  );
                                }
                                final dIso = isoDate(y, m0, d);
                                final isToday = dIso == todayIso;
                                final isSel = d == day;
                                final dayTasks = sortCalTasks(
                                  calState.d['$d'] ?? const [],
                                );
                                return InkWell(
                                  onTap: () => setState(() => _selectedDay = d),
                                  child: Container(
                                    height: 66,
                                    padding: const EdgeInsets.all(3),
                                    decoration: BoxDecoration(
                                      color: isSel
                                          ? cs.primaryContainer
                                              .withValues(alpha: 0.55)
                                          : isToday
                                              ? cs.primary
                                                  .withValues(alpha: 0.12)
                                              : isFri
                                                  ? cs.surfaceContainerHighest
                                                      .withValues(alpha: 0.4)
                                                  : null,
                                      border: Border.all(
                                        color: isToday
                                            ? cs.primary
                                            : isSel
                                                ? cs.primary
                                                    .withValues(alpha: 0.6)
                                                : cs.outlineVariant,
                                        width: isToday ? 1.5 : 0.5,
                                      ),
                                    ),
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 4,
                                            vertical: 1,
                                          ),
                                          decoration: isToday
                                              ? BoxDecoration(
                                                  color: cs.primary,
                                                  borderRadius:
                                                      BorderRadius.circular(4),
                                                )
                                              : null,
                                          child: Text(
                                            toBnDigits(d),
                                            style: TextStyle(
                                              fontSize: 11.5,
                                              fontWeight: FontWeight.w700,
                                              color: isToday
                                                  ? cs.onPrimary
                                                  : cs.primary,
                                            ),
                                          ),
                                        ),
                                        const SizedBox(height: 2),
                                        for (final t in dayTasks.take(2))
                                          Text(
                                            t.t,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              fontSize: 9.5,
                                              height: 1.15,
                                              decoration: t.d
                                                  ? TextDecoration.lineThrough
                                                  : null,
                                              color: t.d
                                                  ? cs.onSurfaceVariant
                                                  : cs.onSurface,
                                            ),
                                          ),
                                        if (dayTasks.length > 2)
                                          Text(
                                            '+${toBnDigits(dayTasks.length - 2)}',
                                            style: TextStyle(
                                              fontSize: 9,
                                              fontWeight: FontWeight.w700,
                                              color: cs.primary,
                                            ),
                                          ),
                                      ],
                                    ),
                                  ),
                                );
                              },
                            ),
                          ),
                      ],
                    ),
                ],
              ),
            ),
          ),
        ),

        // Selected Day Tasks Card
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        '${toBnDigits(day)} ${mb[m0]} ${toBnDigits(y)} — কাজ (${toBnDigits(selectedTasks.length)})',
                        style: const TextStyle(
                          fontSize: 15.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    if (!_calendarExpanded)
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          IconButton(
                            visualDensity: VisualDensity.compact,
                            onPressed: () {
                              if (day > 1) {
                                setState(() => _selectedDay = day - 1);
                              }
                            },
                            icon: const Icon(Icons.chevron_left, size: 18),
                          ),
                          IconButton(
                            visualDensity: VisualDensity.compact,
                            onPressed: () {
                              if (day < nDays) {
                                setState(() => _selectedDay = day + 1);
                              }
                            },
                            icon: const Icon(Icons.chevron_right, size: 18),
                          ),
                        ],
                      ),
                  ],
                ),
                const SizedBox(height: 6),
                if (selectedTasks.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Text(
                      'এই দিনে কোনো কাজ নেই',
                      style: TextStyle(color: cs.onSurfaceVariant),
                    ),
                  ),
                for (final t in selectedTasks)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    dense: true,
                    leading: Checkbox(
                      value: t.d,
                      onChanged: (v) =>
                          vm.toggleCalTask(y, m0, day, t.u, v ?? false),
                    ),
                    title: Text(
                      t.t,
                      style: TextStyle(
                        decoration: t.d ? TextDecoration.lineThrough : null,
                        color: t.d ? cs.onSurfaceVariant : null,
                      ),
                    ),
                    subtitle: (t.tm != null && t.tm!.isNotEmpty)
                        ? Text(
                            formatTimeBn(t.tm),
                            style: TextStyle(
                              color: cs.primary,
                              fontWeight: FontWeight.w600,
                            ),
                          )
                        : null,
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          icon: Icon(
                            Icons.access_time,
                            size: 18,
                            color: t.tm != null ? cs.primary : null,
                          ),
                          onPressed: () async {
                            final res = await showTimePicker(
                              context: context,
                              initialTime: TimeOfDay.now(),
                            );
                            if (res != null) {
                              vm.updateCalTask(
                                y,
                                m0,
                                day,
                                t.u,
                                tm: _fmtPicked(res),
                              );
                            }
                          },
                        ),
                        IconButton(
                          icon: const Icon(Icons.close, size: 18),
                          onPressed: () => vm.deleteCalTask(y, m0, day, t.u),
                        ),
                      ],
                    ),
                  ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _taskCtrl,
                        decoration: const InputDecoration(
                          hintText: 'কাজ যোগ করুন...',
                          isDense: true,
                        ),
                        onSubmitted: (v) {
                          if (v.trim().isEmpty) return;
                          vm.addCalTask(
                            y,
                            m0,
                            day,
                            v,
                            tm: _pickedTime != null
                                ? _fmtPicked(_pickedTime!)
                                : null,
                          );
                          _taskCtrl.clear();
                          setState(() => _pickedTime = null);
                        },
                      ),
                    ),
                    const SizedBox(width: 6),
                    IconButton.outlined(
                      tooltip: 'সময়',
                      onPressed: () async {
                        final res = await showTimePicker(
                          context: context,
                          initialTime: _pickedTime ?? TimeOfDay.now(),
                        );
                        if (res != null) setState(() => _pickedTime = res);
                      },
                      icon: Icon(
                        Icons.schedule,
                        color: _pickedTime != null ? cs.primary : null,
                      ),
                    ),
                    const SizedBox(width: 4),
                    FilledButton(
                      onPressed: () {
                        if (_taskCtrl.text.trim().isEmpty) return;
                        vm.addCalTask(
                          y,
                          m0,
                          day,
                          _taskCtrl.text,
                          tm: _pickedTime != null
                              ? _fmtPicked(_pickedTime!)
                              : null,
                        );
                        _taskCtrl.clear();
                        setState(() => _pickedTime = null);
                      },
                      child: const Text('যোগ'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
