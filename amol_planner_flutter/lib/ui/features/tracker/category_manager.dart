import 'package:flutter/material.dart';

import '../../../domain/models.dart';
import '../../core/planner_vm.dart';

Future<void> showCategoryManagerDialog(
  BuildContext context,
  PlannerViewModel vm,
) async {
  final newCtrl = TextEditingController();
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (ctx) => ListenableBuilder(
      listenable: vm,
      builder: (ctx, _) {
        final cats = vm.cfg.cats;
        final cs = Theme.of(ctx).colorScheme;
        return Padding(
          padding: EdgeInsets.fromLTRB(
            16,
            16,
            16,
            MediaQuery.of(ctx).viewInsets.bottom + 20,
          ),
          child: SizedBox(
            height: MediaQuery.of(ctx).size.height * 0.72,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  'ক্যাটাগরি ম্যানেজার',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 4),
                Text(
                  'ক্যাটাগরি সাজান, রিনেম করুন এবং প্রতিটি ক্যাটাগরির জন্য রিমাইন্ডার সময় সেট করুন।',
                  style: TextStyle(fontSize: 12.5, color: cs.onSurfaceVariant),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: newCtrl,
                        decoration: const InputDecoration(
                          hintText: 'নতুন ক্যাটাগরির নাম...',
                          isDense: true,
                        ),
                        onSubmitted: (v) {
                          if (v.trim().isEmpty) return;
                          vm.addCategory(v);
                          newCtrl.clear();
                        },
                      ),
                    ),
                    const SizedBox(width: 8),
                    FilledButton(
                      onPressed: () {
                        if (newCtrl.text.trim().isEmpty) return;
                        vm.addCategory(newCtrl.text);
                        newCtrl.clear();
                      },
                      child: const Text('যোগ'),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Expanded(
                  child: ListView.separated(
                    itemCount: cats.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 6),
                    itemBuilder: (ctx, i) {
                      final cat = cats[i];
                      return Card(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 6,
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      cat.n,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                    Text(
                                      '${toBnDigits(cat.h.length)}টি অভ্যাস${cat.ntf == true && cat.tm != null ? ' · 🔔 ${formatTimeBn(cat.tm)}' : ''}',
                                      style: TextStyle(
                                        fontSize: 12,
                                        color: cs.onSurfaceVariant,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              IconButton(
                                tooltip: 'নোটিফিকেশন সময়',
                                icon: Icon(
                                  cat.ntf == true
                                      ? Icons.notifications_active
                                      : Icons.notifications_none,
                                  color: cat.ntf == true ? cs.primary : null,
                                  size: 20,
                                ),
                                onPressed: () async {
                                  if (cat.ntf == true) {
                                    vm.updateCategoryNotification(
                                      i,
                                      clearTime: true,
                                    );
                                    return;
                                  }
                                  final picked = await showTimePicker(
                                    context: ctx,
                                    initialTime: TimeOfDay.now(),
                                  );
                                  if (picked != null) {
                                    final tm =
                                        '${picked.hour.toString().padLeft(2, '0')}:${picked.minute.toString().padLeft(2, '0')}';
                                    vm.updateCategoryNotification(
                                      i,
                                      ntf: true,
                                      tm: tm,
                                    );
                                  }
                                },
                              ),
                              IconButton(
                                tooltip: 'রিনেম',
                                icon: const Icon(Icons.edit_outlined, size: 19),
                                onPressed: () async {
                                  final ctrl =
                                      TextEditingController(text: cat.n);
                                  final ok = await showDialog<bool>(
                                    context: ctx,
                                    builder: (dCtx) => AlertDialog(
                                      title: const Text('ক্যাটাগরি নাম বদলান'),
                                      content: TextField(controller: ctrl),
                                      actions: [
                                        TextButton(
                                          onPressed: () =>
                                              Navigator.pop(dCtx, false),
                                          child: const Text('বাতিল'),
                                        ),
                                        FilledButton(
                                          onPressed: () =>
                                              Navigator.pop(dCtx, true),
                                          child: const Text('সংরক্ষণ'),
                                        ),
                                      ],
                                    ),
                                  );
                                  if (ok == true) {
                                    vm.renameCategory(i, ctrl.text);
                                  }
                                },
                              ),
                              IconButton(
                                tooltip: 'ওপরে',
                                icon: const Icon(Icons.arrow_upward, size: 18),
                                onPressed: i > 0
                                    ? () => vm.moveCategory(i, -1)
                                    : null,
                              ),
                              IconButton(
                                tooltip: 'নিচে',
                                icon:
                                    const Icon(Icons.arrow_downward, size: 18),
                                onPressed: i < cats.length - 1
                                    ? () => vm.moveCategory(i, 1)
                                    : null,
                              ),
                              IconButton(
                                tooltip: 'মুছুন',
                                icon: const Icon(Icons.delete_outline,
                                    size: 19),
                                onPressed: () => vm.deleteCategory(i),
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
        );
      },
    ),
  );
}
