import 'package:flutter/material.dart';

import '../../../domain/constants.dart';
import '../../../domain/models.dart';
import '../../core/planner_vm.dart';

class DailyView extends StatefulWidget {
  const DailyView({super.key, required this.vm});

  final PlannerViewModel vm;

  @override
  State<DailyView> createState() => _DailyViewState();
}

class _DailyViewState extends State<DailyView> {
  final _taskCtrl = TextEditingController();
  TimeOfDay? _pickedTime;

  @override
  void dispose() {
    _taskCtrl.dispose();
    super.dispose();
  }

  String _fmtPicked(TimeOfDay t) =>
      '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

  double _dayRatio(DateTime dt) {
    final y = dt.year;
    final m0 = dt.month - 1;
    final d = dt.day;
    final mState = widget.vm.monthOf(y, m0);
    final tasks = widget.vm.calOf(y, m0).d['$d'] ?? [];
    var tot = tasks.length;
    var done = tasks.where((t) => t.d).length;
    for (final cat in widget.vm.catsOf(y, m0)) {
      for (final h in cat.h) {
        if (isHabitScheduled(h, m0, d, y)) {
          tot++;
          if ((mState.c[h.id] ?? const []).contains(d)) done++;
        }
      }
    }
    return tot == 0 ? 0 : done / tot;
  }

  Future<void> _pickTaskTime({String? current, required void Function(String) onSet}) async {
    var init = TimeOfDay.now();
    if (current != null && RegExp(r'^\d{2}:\d{2}$').hasMatch(current)) {
      final p = current.split(':').map(int.parse).toList();
      init = TimeOfDay(hour: p[0], minute: p[1]);
    }
    final res = await showTimePicker(context: context, initialTime: init);
    if (res != null) onSet(_fmtPicked(res));
  }

  @override
  Widget build(BuildContext context) {
    final vm = widget.vm;
    final cs = Theme.of(context).colorScheme;
    final sel = vm.selectedDaily;
    final y = sel.year;
    final m0 = sel.month - 1;
    final d = sel.day;
    final todayIso = formatIso(DateTime.now());
    final selIso = formatIso(sel);

    final mState = vm.monthOf(y, m0);
    final calState = vm.calOf(y, m0);
    final tasks = sortCalTasks(calState.d['$d'] ?? []);
    final cats = vm.catsOf(y, m0);

    var tot = tasks.length;
    var done = tasks.where((t) => t.d).length;
    for (final cat in cats) {
      for (final h in cat.h) {
        if (isHabitScheduled(h, m0, d, y)) {
          tot++;
          if ((mState.c[h.id] ?? const []).contains(d)) done++;
        }
      }
    }
    final pct = tot == 0 ? 0 : ((done / tot) * 100).round();

    return ListView(
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 88),
      children: [
        // Clear, unified Date Switcher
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
                onPressed: () =>
                    vm.setDailyDate(sel.subtract(const Duration(days: 1))),
                icon: const Icon(Icons.chevron_left),
                tooltip: 'আগের দিন',
                visualDensity: VisualDensity.compact,
              ),
              Expanded(
                child: InkWell(
                  borderRadius: BorderRadius.circular(10),
                  onTap: () async {
                    final picked = await showDatePicker(
                      context: context,
                      initialDate: sel,
                      firstDate: DateTime(2020),
                      lastDate: DateTime(2035),
                    );
                    if (picked != null) vm.setDailyDate(picked);
                  },
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.calendar_today_outlined,
                          size: 15,
                          color: cs.primary,
                        ),
                        const SizedBox(width: 6),
                        Flexible(
                          child: Text(
                            '${df[jsWeekday(sel)]}, ${toBnDigits(d)} ${mb[m0]} ${toBnDigits(y)}',
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 14.5,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              if (selIso != todayIso)
                Padding(
                  padding: const EdgeInsets.only(right: 2),
                  child: TextButton(
                    style: TextButton.styleFrom(
                      visualDensity: VisualDensity.compact,
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                    ),
                    onPressed: () => vm.setDailyDate(DateTime.now()),
                    child: const Text('আজ'),
                  ),
                ),
              IconButton(
                onPressed: () =>
                    vm.setDailyDate(sel.add(const Duration(days: 1))),
                icon: const Icon(Icons.chevron_right),
                tooltip: 'পরের দিন',
                visualDensity: VisualDensity.compact,
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),

        // 7-day strip: current/selected date at LEFT, previous days to RIGHT
        SizedBox(
          height: 74,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: 7,
            separatorBuilder: (_, _) => const SizedBox(width: 8),
            itemBuilder: (context, idx) {
              final dt = sel.subtract(Duration(days: idx));
              final isSel = idx == 0;
              final isToday = formatIso(dt) == todayIso;
              final ratio = _dayRatio(dt);
              return InkWell(
                borderRadius: BorderRadius.circular(14),
                onTap: () => vm.setDailyDate(dt),
                child: Container(
                  width: 58,
                  padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 6),
                  decoration: BoxDecoration(
                    color: isSel ? cs.primary : cs.surface,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: isSel ? cs.primary : cs.outlineVariant,
                    ),
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            df[jsWeekday(dt)],
                            style: TextStyle(
                              fontSize: 11,
                              color: isSel
                                  ? cs.onPrimary.withValues(alpha: 0.9)
                                  : cs.onSurfaceVariant,
                            ),
                          ),
                          if (isToday) ...[
                            const SizedBox(width: 3),
                            Container(
                              width: 5,
                              height: 5,
                              decoration: BoxDecoration(
                                color: isSel ? cs.onPrimary : cs.primary,
                                shape: BoxShape.circle,
                              ),
                            ),
                          ],
                        ],
                      ),
                      Text(
                        toBnDigits(dt.day),
                        style: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w700,
                          color: isSel ? cs.onPrimary : cs.onSurface,
                        ),
                      ),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(4),
                        child: LinearProgressIndicator(
                          value: ratio,
                          minHeight: 4,
                          backgroundColor: isSel
                              ? cs.onPrimary.withValues(alpha: 0.28)
                              : cs.surfaceContainerHighest,
                          valueColor: AlwaysStoppedAnimation(
                            isSel ? cs.onPrimary : cs.primary,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
        const SizedBox(height: 12),

        // Hero progress card
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [cs.primary, cs.primary.withValues(alpha: 0.78)],
            ),
            borderRadius: BorderRadius.circular(20),
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      selIso == todayIso ? greetingBn() : 'নির্বাচিত দিন',
                      style: TextStyle(
                        color: cs.onPrimary.withValues(alpha: 0.88),
                        fontSize: 13,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${df[jsWeekday(sel)]}, ${toBnDigits(d)} ${mb[m0]} ${toBnDigits(y)}',
                      style: TextStyle(
                        color: cs.onPrimary,
                        fontSize: 19,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      tot == 0
                          ? 'কোনো অভ্যাস বা কাজ নেই'
                          : pct == 100
                              ? 'মাশাআল্লাহ! সব সম্পন্ন হয়েছে'
                              : '${toBnDigits(done)}/${toBnDigits(tot)} সম্পন্ন · আরও ${toBnDigits(tot - done)}টি বাকি',
                      style: TextStyle(
                        color: cs.onPrimary.withValues(alpha: 0.92),
                        fontSize: 13.5,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              SizedBox(
                width: 68,
                height: 68,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    CircularProgressIndicator(
                      value: tot == 0 ? 0 : done / tot,
                      strokeWidth: 7,
                      backgroundColor: cs.onPrimary.withValues(alpha: 0.25),
                      valueColor: AlwaysStoppedAnimation(cs.onPrimary),
                    ),
                    Text(
                      '${toBnDigits(pct)}%',
                      style: TextStyle(
                        color: cs.onPrimary,
                        fontWeight: FontWeight.w700,
                        fontSize: 15,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),

        // Calendar Tasks Card (full width, clean horizontal rows)
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(Icons.event_note, size: 19, color: cs.primary),
                    const SizedBox(width: 6),
                    const Expanded(
                      child: Text(
                        'ক্যালেন্ডারের কাজ',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    Text(
                      '${toBnDigits(tasks.where((t) => t.d).length)}/${toBnDigits(tasks.length)}',
                      style: TextStyle(
                        color: cs.onSurfaceVariant,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: LinearProgressIndicator(
                    value: tasks.isEmpty
                        ? 0
                        : tasks.where((t) => t.d).length / tasks.length,
                    minHeight: 5,
                  ),
                ),
                const SizedBox(height: 8),
                for (final t in tasks)
                  Container(
                    margin: const EdgeInsets.only(bottom: 6),
                    decoration: BoxDecoration(
                      color: cs.surfaceContainerLow,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: cs.outlineVariant),
                    ),
                    child: Row(
                      children: [
                        Checkbox(
                          value: t.d,
                          onChanged: (v) =>
                              vm.toggleCalTask(y, m0, d, t.u, v ?? false),
                        ),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                t.t,
                                style: TextStyle(
                                  fontSize: 14.5,
                                  decoration: t.d
                                      ? TextDecoration.lineThrough
                                      : null,
                                  color: t.d ? cs.onSurfaceVariant : null,
                                ),
                              ),
                              if (t.tm != null && t.tm!.isNotEmpty)
                                Padding(
                                  padding: const EdgeInsets.only(top: 2),
                                  child: Text(
                                    formatTimeBn(t.tm),
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w600,
                                      color: cs.primary,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                        IconButton(
                          icon: Icon(
                            Icons.access_time,
                            size: 18,
                            color: t.tm != null ? cs.primary : cs.onSurfaceVariant,
                          ),
                          tooltip: 'সময় নির্ধারণ',
                          onPressed: () => _pickTaskTime(
                            current: t.tm,
                            onSet: (tm) =>
                                vm.updateCalTask(y, m0, d, t.u, tm: tm),
                          ),
                        ),
                        IconButton(
                          icon: const Icon(Icons.close, size: 18),
                          tooltip: 'মুছুন',
                          onPressed: () => vm.deleteCalTask(y, m0, d, t.u),
                        ),
                      ],
                    ),
                  ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _taskCtrl,
                        decoration: const InputDecoration(
                          hintText: 'নতুন ক্যালেন্ডার কাজ লিখুন...',
                          isDense: true,
                        ),
                        onSubmitted: (v) {
                          if (v.trim().isEmpty) return;
                          vm.addCalTask(
                            y,
                            m0,
                            d,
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
                      tooltip: 'সময় বাছুন',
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
                          d,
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
        const SizedBox(height: 10),

        // Habit Categories
        for (final cat in cats)
          Builder(
            builder: (context) {
              final active = cat.h
                  .where((h) => isHabitScheduled(h, m0, d, y))
                  .toList();
              if (active.isEmpty) return const SizedBox.shrink();
              final cDone = active
                  .where((h) => (mState.c[h.id] ?? const []).contains(d))
                  .length;
              return Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Card(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(14, 12, 14, 8),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                cat.n,
                                style: const TextStyle(
                                  fontSize: 15.5,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            Text(
                              '${toBnDigits(cDone)}/${toBnDigits(active.length)}',
                              style: TextStyle(
                                color: cs.onSurfaceVariant,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(4),
                          child: LinearProgressIndicator(
                            value: cDone / active.length,
                            minHeight: 4,
                          ),
                        ),
                        const SizedBox(height: 4),
                        for (final h in active)
                          CheckboxListTile(
                            contentPadding: EdgeInsets.zero,
                            dense: true,
                            controlAffinity: ListTileControlAffinity.leading,
                            value: (mState.c[h.id] ?? const []).contains(d),
                            title: Text(
                              h.n,
                              style: TextStyle(
                                fontSize: 14.5,
                                decoration:
                                    (mState.c[h.id] ?? const []).contains(d)
                                        ? TextDecoration.lineThrough
                                        : null,
                                color: (mState.c[h.id] ?? const []).contains(d)
                                    ? cs.onSurfaceVariant
                                    : null,
                              ),
                            ),
                            onChanged: (v) =>
                                vm.toggleHabit(y, m0, h.id, d, v ?? false),
                          ),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
      ],
    );
  }
}
