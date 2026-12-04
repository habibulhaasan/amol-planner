import 'package:flutter/material.dart';

import '../../../domain/models.dart';
import '../../core/planner_vm.dart';
import '../reminders/reminders_view.dart';
import '../settings/settings_view.dart';

class MoreView extends StatelessWidget {
  const MoreView({super.key, required this.vm});

  final PlannerViewModel vm;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final activeReminders = vm.cfg.reminders.where((r) => r.enabled).length;
    final totalReminders = vm.cfg.reminders.length;

    return ListView(
      padding: const EdgeInsets.all(14),
      children: [
        Card(
          child: ListTile(
            leading: CircleAvatar(
              backgroundColor: cs.primaryContainer,
              child: Icon(Icons.alarm_on_outlined, color: cs.onPrimaryContainer),
            ),
            title: const Text(
              'রিমাইন্ডার',
              style: TextStyle(fontWeight: FontWeight.w700),
            ),
            subtitle: Text(
              'দরুদ, ইস্তিগফার, তাসবীহ ও কাস্টম বিরতি (${toBnDigits(activeReminders)}/${toBnDigits(totalReminders)} চালু)',
              style: const TextStyle(fontSize: 12),
            ),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => ListenableBuilder(
                  listenable: vm,
                  builder: (_, _) => RemindersView(vm: vm),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 8),
        Card(
          child: ListTile(
            leading: CircleAvatar(
              backgroundColor: cs.secondaryContainer,
              child: Icon(Icons.settings_outlined, color: cs.onSecondaryContainer),
            ),
            title: const Text(
              'সেটিংস',
              style: TextStyle(fontWeight: FontWeight.w700),
            ),
            subtitle: const Text(
              'থিম, PDF/JSON ব্যাকআপ, প্রোফাইল ও লগ-আউট',
              style: TextStyle(fontSize: 12),
            ),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => ListenableBuilder(
                  listenable: vm,
                  builder: (_, _) => SettingsView(vm: vm),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
