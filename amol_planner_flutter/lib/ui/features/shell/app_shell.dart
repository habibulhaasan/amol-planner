import 'package:flutter/material.dart';

import '../../core/planner_vm.dart';
import '../add/add_item_sheet.dart';
import '../calendar/calendar_view.dart';
import '../daily/daily_view.dart';
import '../history/history_view.dart';
import '../more/more_view.dart';
import '../settings/settings_view.dart';
import '../tracker/tracker_view.dart';

class AppShell extends StatefulWidget {
  const AppShell({super.key, required this.vm});

  final PlannerViewModel vm;

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  bool _checkedNotif = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _checkNotifPermission());
  }

  Future<void> _checkNotifPermission() async {
    if (_checkedNotif || !mounted) return;
    _checkedNotif = true;
    final enabled = await widget.vm.areNotificationsEnabled();
    if (!enabled && mounted) {
      await showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          icon: const Icon(Icons.notifications_active_outlined, size: 32),
          title: const Text('নোটিফিকেশন অনুমতি'),
          content: const Text(
            'নির্ধারিত সময়ে ক্যালেন্ডারের কাজ ও অভ্যাসের রিমাইন্ডার পেতে নোটিফিকেশন অনুমতি চালু করুন।',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('পরে'),
            ),
            FilledButton(
              onPressed: () async {
                Navigator.pop(ctx);
                await widget.vm.requestNotificationPermission();
              },
              child: const Text('অনুমতি দিন'),
            ),
          ],
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final vm = widget.vm;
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
            ClipRRect(
              borderRadius: BorderRadius.circular(7),
              child: Image.asset(
                'assets/logo.png',
                width: 26,
                height: 26,
                fit: BoxFit.cover,
              ),
            ),
            const SizedBox(width: 8),
            const Text(
              'Amol Planner',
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
          MoreView(vm: vm),
        ],
      ),
      floatingActionButton: vm.tabIndex == 4
          ? null
          : FloatingActionButton(
              tooltip: 'নতুন যোগ করুন',
              onPressed: () => showModalBottomSheet<void>(
                context: context,
                isScrollControlled: true,
                builder: (_) => AddItemSheet(vm: vm),
              ),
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
          NavigationDestination(
            icon: Icon(Icons.apps_outlined),
            selectedIcon: Icon(Icons.apps),
            label: 'আরও',
          ),
        ],
      ),
    );
  }
}
