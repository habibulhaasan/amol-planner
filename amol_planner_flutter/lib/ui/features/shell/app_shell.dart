import 'package:flutter/material.dart';

import '../../core/planner_vm.dart';
import '../calendar/calendar_view.dart';
import '../daily/daily_view.dart';
import '../history/history_view.dart';
import '../settings/settings_view.dart';
import '../tracker/tracker_view.dart';

class AppShell extends StatelessWidget {
  const AppShell({super.key, required this.vm});

  final PlannerViewModel vm;

  Future<void> _showQuickAdd(BuildContext context) async {
    final textCtrl = TextEditingController();
    final catCtrl = TextEditingController(
      text: vm.cfg.cats.isNotEmpty ? vm.cfg.cats.first.n : 'সাধারণ',
    );
    var isCal = true;
    TimeOfDay? pickedTime;
    var date = vm.selectedDaily;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModal) => Padding(
          padding: EdgeInsets.fromLTRB(
            16,
            16,
            16,
            MediaQuery.of(ctx).viewInsets.bottom + 18,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'নতুন যোগ করুন',
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 10),
              SegmentedButton<bool>(
                segments: const [
                  ButtonSegment(value: true, label: Text('ক্যালেন্ডারের কাজ')),
                  ButtonSegment(value: false, label: Text('অভ্যাস')),
                ],
                selected: {isCal},
                onSelectionChanged: (s) => setModal(() => isCal = s.first),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: textCtrl,
                autofocus: true,
                decoration: InputDecoration(
                  labelText: isCal ? 'কাজের নাম' : 'অভ্যাসের নাম',
                ),
              ),
              const SizedBox(height: 10),
              if (isCal)
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () async {
                          final d = await showDatePicker(
                            context: ctx,
                            initialDate: date,
                            firstDate: DateTime(2020),
                            lastDate: DateTime(2035),
                          );
                          if (d != null) setModal(() => date = d);
                        },
                        icon: const Icon(Icons.calendar_today, size: 16),
                        label: Text('${date.day}/${date.month}/${date.year}'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () async {
                          final t = await showTimePicker(
                            context: ctx,
                            initialTime: pickedTime ?? TimeOfDay.now(),
                          );
                          if (t != null) setModal(() => pickedTime = t);
                        },
                        icon: const Icon(Icons.access_time, size: 16),
                        label: Text(
                          pickedTime == null
                              ? 'সময় (ঐচ্ছিক)'
                              : pickedTime!.format(ctx),
                        ),
                      ),
                    ),
                  ],
                )
              else
                TextField(
                  controller: catCtrl,
                  decoration: const InputDecoration(labelText: 'ক্যাটাগরি'),
                ),
              const SizedBox(height: 14),
              FilledButton(
                onPressed: () {
                  final v = textCtrl.text.trim();
                  if (v.isEmpty) return;
                  if (isCal) {
                    final tm = pickedTime == null
                        ? null
                        : '${pickedTime!.hour.toString().padLeft(2, '0')}:${pickedTime!.minute.toString().padLeft(2, '0')}';
                    vm.addCalTask(
                      date.year,
                      date.month - 1,
                      date.day,
                      v,
                      tm: tm,
                    );
                  } else {
                    vm.addHabit(catCtrl.text, v);
                  }
                  Navigator.pop(ctx);
                },
                child: const Text('যোগ করুন'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final statusLabel = !vm.online
        ? 'অফলাইন'
        : vm.hasPendingWrites
            ? 'সিঙ্ক হচ্ছে'
            : null;

    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: [
            Icon(Icons.nights_stay_rounded, color: cs.primary, size: 22),
            const SizedBox(width: 8),
            const Text(
              'আমল প্ল্যানার',
              style: TextStyle(fontWeight: FontWeight.w700, fontSize: 18),
            ),
            if (statusLabel != null) ...[
              const SizedBox(width: 8),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: !vm.online
                      ? cs.errorContainer
                      : cs.secondaryContainer,
                  borderRadius: BorderRadius.circular(99),
                ),
                child: Text(
                  statusLabel,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: !vm.online
                        ? cs.onErrorContainer
                        : cs.onSecondaryContainer,
                  ),
                ),
              ),
            ],
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'ডার্ক মোড',
            icon: const Icon(Icons.contrast),
            onPressed: vm.toggleDark,
          ),
          IconButton(
            tooltip: 'সেটিংস',
            icon: const Icon(Icons.settings_outlined),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => ListenableBuilder(
                  listenable: vm,
                  builder: (_, _) => SettingsView(vm: vm),
                ),
              ),
            ),
          ),
        ],
      ),
      body: IndexedStack(
        index: vm.tabIndex,
        children: [
          DailyView(vm: vm),
          TrackerView(vm: vm),
          CalendarView(vm: vm),
          HistoryView(vm: vm),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        tooltip: 'নতুন যোগ করুন',
        onPressed: () => _showQuickAdd(context),
        child: const Icon(Icons.add),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: vm.tabIndex,
        onDestinationSelected: vm.setTab,
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.event_available_outlined),
            selectedIcon: Icon(Icons.event_available),
            label: 'দৈনিক',
          ),
          NavigationDestination(
            icon: Icon(Icons.checklist_outlined),
            selectedIcon: Icon(Icons.checklist),
            label: 'ট্র্যাকার',
          ),
          NavigationDestination(
            icon: Icon(Icons.calendar_month_outlined),
            selectedIcon: Icon(Icons.calendar_month),
            label: 'ক্যালেন্ডার',
          ),
          NavigationDestination(
            icon: Icon(Icons.history_outlined),
            selectedIcon: Icon(Icons.history),
            label: 'ইতিহাস',
          ),
        ],
      ),
    );
  }
}
