import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../../data/services/pdf_export_service.dart';
import '../../../domain/constants.dart';
import '../../../domain/models.dart';
import '../../core/planner_vm.dart';
import '../tracker/category_manager.dart';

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

  Future<void> _exportJson(BuildContext context) async {
    try {
      final jsonStr = vm.exportBackupJson();
      final dir = await getTemporaryDirectory();
      final file = File(
        '${dir.path}/amol-planner-backup-${formatIso(DateTime.now())}.json',
      );
      await file.writeAsString(jsonStr);
      await Share.shareXFiles([XFile(file.path)], text: 'Amol Planner Backup');
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('এক্সপোর্ট করা যায়নি: $e')),
        );
      }
    }
  }

  Future<void> _importJson(BuildContext context) async {
    try {
      final res = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['json'],
      );
      final path = res?.files.single.path;
      if (path == null) return;
      final raw = await File(path).readAsString();
      vm.importBackupJson(raw);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('ব্যাকআপ সফলভাবে ইম্পোর্ট হয়েছে')),
        );
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('ইম্পোর্ট ব্যর্থ হয়েছে: $e')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final u = vm.user;
    final displayName = (u?.displayName ?? '').trim();
    final email = (u?.email ?? '').trim();
    final isGuest = u?.isAnonymous ?? false;
    final userTitle = isGuest
        ? 'অতিথি'
        : (displayName.isNotEmpty
            ? displayName
            : (email.isNotEmpty ? email : 'অ্যাকাউন্ট'));
    final userEmailLine = isGuest
        ? 'গেস্ট অ্যাকাউন্ট'
        : (displayName.isNotEmpty && email.isNotEmpty ? email : null);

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
                'ক্যালেন্ডার ও অভ্যাসের নোটিফিকেশন',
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
            child: ListTile(
              leading: const Icon(Icons.battery_saver_outlined),
              title: const Text(
                'ব্যাটারি অপ্টিমাইজেশন বন্ধ করুন',
                style: TextStyle(fontWeight: FontWeight.w600),
              ),
              subtitle: const Text(
                'অ্যাপ বন্ধ/স্লিপ অবস্থায় সময়মতো নোটিফিকেশন পেতে Amol Planner-কে "Unrestricted / Don\'t optimize" করুন',
              ),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => vm.openBatteryOptimizationSettings(),
            ),
          ),
          const SizedBox(height: 10),
          Card(
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.folder_open_outlined),
                  title: const Text('ক্যাটাগরি ম্যানেজার'),
                  subtitle: const Text(
                      'ক্যাটাগরি সাজানো, রিনেম ও নোটিফিকেশন সময় সেট করুন'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => showCategoryManagerDialog(context, vm),
                ),
                const Divider(height: 1),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Icon(Icons.picture_as_pdf_outlined, size: 20),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'PDF ডাউনলোড (${mb[vm.viewMonth0]} ${toBnDigits(vm.viewYear)})',
                                  style: const TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                Text(
                                  'ওয়েব ফরম্যাটে অভ্যাস ট্র্যাকার ও ক্যালেন্ডার',
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    color: cs.onSurfaceVariant,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton(
                              onPressed: () => PdfExportService.shareHabitPdf(
                                y: vm.viewYear,
                                m0: vm.viewMonth0,
                                cfg: vm.cfg,
                                mState: vm.monthOf(vm.viewYear, vm.viewMonth0),
                                cats: vm.catsOf(vm.viewYear, vm.viewMonth0),
                              ),
                              child: const Text('অভ্যাস ট্র্যাকার'),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: OutlinedButton(
                              onPressed: () => PdfExportService.shareCalendarPdf(
                                y: vm.viewYear,
                                m0: vm.viewMonth0,
                                cfg: vm.cfg,
                                calState: vm.calOf(vm.viewYear, vm.viewMonth0),
                              ),
                              child: const Text('ক্যালেন্ডার'),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const Divider(height: 1),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Icon(Icons.import_export, size: 20),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  'ডেটা ইম্পোর্ট ও এক্সপোর্ট (JSON)',
                                  style: TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                Text(
                                  'সম্পূর্ণ ব্যাকআপ সেভ বা রিস্টোর করুন',
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    color: cs.onSurfaceVariant,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton(
                              onPressed: () => _exportJson(context),
                              child: const Text('এক্সপোর্ট'),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: OutlinedButton(
                              onPressed: () => _importJson(context),
                              child: const Text('ইম্পোর্ট'),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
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
                        onSelectionChanged: (s) => vm.setThemeMode(s.first),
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
              title: Text(userTitle),
              subtitle: Text(
                [
                  ?userEmailLine,
                  vm.online
                      ? (vm.hasPendingWrites
                          ? 'ডেটা সিঙ্ক হচ্ছে...'
                          : 'অনলাইন · সিঙ্কড')
                      : 'অফলাইন মোড (সংযোগ পেলে সিঙ্ক হবে)',
                ].join('\n'),
              ),
              isThreeLine: userEmailLine != null,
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
