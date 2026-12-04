import 'package:flutter/material.dart';

import '../../../domain/constants.dart';
import '../../core/planner_vm.dart';

class SettingsView extends StatelessWidget {
  const SettingsView({super.key, required this.vm});

  final PlannerViewModel vm;

  static const _startOptions = [
    ('d', 'দৈনিক চেক'),
    ('h', 'অভ্যাস ট্র্যাকার'),
    ('c', 'ক্যালেন্ডার'),
    ('t', 'কাজের ইতিহাস'),
    ('last', 'শেষ দেখা পাতা'),
  ];

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final u = vm.user;
    final userName = (u?.isAnonymous ?? false)
        ? 'অতিথি'
        : (u?.displayName ?? u?.email ?? 'অ্যাকাউন্ট');

    return Scaffold(
      appBar: AppBar(title: const Text('সেটিংস')),
      body: ListView(
        padding: const EdgeInsets.all(14),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'লগইনের পর প্রথম পাতা',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'অ্যাপ খোলার পর প্রথমে কোন পাতা দেখাবে তা নির্ধারণ করুন (ওয়েব ও অ্যান্ড্রয়েডে সিঙ্ক হয়)।',
                    style: TextStyle(fontSize: 13, color: cs.onSurfaceVariant),
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final opt in _startOptions)
                        ChoiceChip(
                          label: Text(opt.$2),
                          selected: vm.cfg.startPg == opt.$1,
                          onSelected: (_) {
                            vm.updateConfig((c) => c.startPg = opt.$1);
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(
                                    'প্রাথমিক পাতা “${opt.$2}” সেট হয়েছে'),
                              ),
                            );
                          },
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 10),
          Card(
            child: SwitchListTile(
              title: const Text(
                'ক্যালেন্ডার কাজের নোটিফিকেশন',
                style: TextStyle(fontWeight: FontWeight.w600),
              ),
              subtitle: const Text(
                'নির্ধারিত সময়ে অ্যান্ড্রয়েড নোটিফিকেশন রিমাইন্ডার',
              ),
              value: vm.cfg.ntf,
              onChanged: (on) async {
                if (on) await vm.requestNotificationPermission();
                vm.updateConfig((c) => c.ntf = on);
              },
            ),
          ),
          const SizedBox(height: 10),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'থিম ও প্রদর্শন',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 10,
                    children: [
                      for (final hex in themeColors)
                        InkWell(
                          borderRadius: BorderRadius.circular(99),
                          onTap: () => vm.updateConfig((c) => c.theme = hex),
                          child: Container(
                            width: 34,
                            height: 34,
                            decoration: BoxDecoration(
                              color: parseHexColor(hex),
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: vm.cfg.theme == hex
                                    ? cs.onSurface
                                    : cs.outlineVariant,
                                width: vm.cfg.theme == hex ? 3 : 1,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text('ডার্ক মোড'),
                      SegmentedButton<ThemeMode>(
                        segments: const [
                          ButtonSegment(
                              value: ThemeMode.system, label: Text('অটো')),
                          ButtonSegment(
                              value: ThemeMode.light, label: Text('লাইট')),
                          ButtonSegment(
                              value: ThemeMode.dark, label: Text('ডার্ক')),
                        ],
                        selected: {vm.themeMode},
                        onSelectionChanged: (s) {
                          vm.themeMode = s.first;
                          vm.updateConfig((_) {});
                        },
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text('সপ্তাহ শুরু'),
                      DropdownButton<int>(
                        value: vm.cfg.ws,
                        items: const [
                          DropdownMenuItem(value: 6, child: Text('শনিবার')),
                          DropdownMenuItem(value: 0, child: Text('রবিবার')),
                          DropdownMenuItem(value: 1, child: Text('সোমবার')),
                        ],
                        onChanged: (v) {
                          if (v != null) vm.updateConfig((c) => c.ws = v);
                        },
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 10),
          Card(
            child: ListTile(
              leading: const Icon(Icons.person_outline),
              title: Text(userName),
              subtitle: Text(
                vm.online
                    ? (vm.hasPendingWrites
                        ? 'ডেটা সিঙ্ক হচ্ছে...'
                        : 'অনলাইন · সিঙ্কড')
                    : 'অফলাইন মোড (সংযোগ পেলে সিঙ্ক হবে)',
              ),
              trailing: FilledButton.tonalIcon(
                onPressed: () async {
                  Navigator.of(context).pop();
                  await vm.signOut();
                },
                icon: const Icon(Icons.logout),
                label: const Text('লগ আউট'),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
