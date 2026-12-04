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
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 88),
      children: [
        Row(
          children: [
            IconButton.outlined(
              onPressed: () => vm.shiftMonth(-1),
              icon: const Icon(Icons.chevron_left),
            ),
            Expanded(
              child: Center(
                child: Text(
                  '${mb[m0]} ${toBnDigits(y)}',
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
            IconButton.outlined(
              onPressed: () => vm.shiftMonth(1),
              icon: const Icon(Icons.chevron_right),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(10),
            child: Column(
              children: [
                Row(
                  children: [
                    for (var k = 0; k < 7; k++)
                      Expanded(
                        child: Center(
                          child: Padding(
                            padding: const EdgeInsets.symmetric(vertical: 6),
                            child: Text(
                              df[(ws + k) % 7],
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: cs.primary,
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
                const Divider(height: 1),
                const SizedBox(height: 6),
                for (var r = 0; r < rows; r++)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 4),
                    child: Row(
                      children: [
                        for (var c = 0; c < 7; c++)
                          Expanded(
                            child: Builder(
                              builder: (context) {
                                final idx = r * 7 + c;
                                final d = idx - off + 1;
                                if (d < 1 || d > nDays) {
                                  return const SizedBox(height: 46);
                                }
                                final dIso = isoDate(y, m0, d);
                                final isToday = dIso == todayIso;
                                final isSel = d == day;
                                final dayTasks = calState.d['$d'] ?? const [];
                                final pendingCount =
                                    dayTasks.where((t) => !t.d).length;
                                return InkWell(
                                  borderRadius: BorderRadius.circular(10),
                                  onTap: () => setState(() => _selectedDay = d),
                                  child: Container(
                                    height: 46,
                                    margin: const EdgeInsets.symmetric(
                                        horizontal: 2),
                                    decoration: BoxDecoration(
                                      color: isSel
                                          ? cs.primary
                                          : isToday
                                              ? cs.primaryContainer
                                              : null,
                                      borderRadius: BorderRadius.circular(10),
                                      border: isToday && !isSel
                                          ? Border.all(
                                              color: cs.primary,
                                              width: 1.5,
                                            )
                                          : null,
                                    ),
                                    child: Column(
                                      mainAxisAlignment:
                                          MainAxisAlignment.center,
                                      children: [
                                        Text(
                                          toBnDigits(d),
                                          style: TextStyle(
                                            fontWeight: (isToday || isSel)
                                                ? FontWeight.w700
                                                : FontWeight.w500,
                                            color: isSel
                                                ? cs.onPrimary
                                                : isToday
                                                    ? cs.onPrimaryContainer
                                                    : null,
                                          ),
                                        ),
                                        if (dayTasks.isNotEmpty)
                                          Container(
                                            margin:
                                                const EdgeInsets.only(top: 3),
                                            width: 6,
                                            height: 6,
                                            decoration: BoxDecoration(
                                              shape: BoxShape.circle,
                                              color: isSel
                                                  ? cs.onPrimary
                                                  : pendingCount > 0
                                                      ? cs.primary
                                                      : cs.outline,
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
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${toBnDigits(day)} ${mb[m0]} ${toBnDigits(y)} — কাজ (${toBnDigits(selectedTasks.length)})',
                  style: const TextStyle(
                    fontSize: 15.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 8),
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
                          icon: const Icon(Icons.access_time, size: 18),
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
                          onPressed: () =>
                              vm.deleteCalTask(y, m0, day, t.u),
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
