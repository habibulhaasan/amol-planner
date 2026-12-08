import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';

import '../../../data/services/notification_service.dart';
import '../../../domain/constants.dart';
import '../../../domain/models.dart';
import '../../core/planner_vm.dart';

class RemindersView extends StatelessWidget {
  const RemindersView({super.key, required this.vm});

  final PlannerViewModel vm;

  String _formatInterval(int minutes) {
    if (minutes < 60) return 'প্রতি ${toBnDigits(minutes)} মিনিট';
    final h = minutes ~/ 60;
    final m = minutes % 60;
    if (m == 0) return 'প্রতি ${toBnDigits(h)} ঘণ্টা';
    return 'প্রতি ${toBnDigits(h)} ঘণ্টা ${toBnDigits(m)} মি.';
  }

  Future<void> _openReminderEditor(
    BuildContext context, {
    ZikrReminder? existing,
  }) async {
    final titleCtrl = TextEditingController(text: existing?.title ?? '');
    final isDefaultReminderItem =
        existing != null && isDefaultReminder(existing.id);
    int intervalMin = existing?.intervalMin ?? 60;
    final customMinCtrl = TextEditingController(text: '$intervalMin');
    bool hasQuietRange =
        existing == null || (existing.stopFrom != null && existing.stopTo != null);
    String stopFrom = existing?.stopFrom ?? '22:00';
    String stopTo = existing?.stopTo ?? '05:00';
    String sound = existing?.sound ?? 'darud_ar';
    String? soundUri = existing?.soundUri;
    String? soundName = existing?.soundName;
    String? startAt = existing?.startAt;
    String audioStream = existing?.audioStream ?? 'notification';
    String displayMode = existing?.displayMode ?? 'panel';

    TimeOfDay parseTod(String hhmm, TimeOfDay fallback) {
      final parts = hhmm.split(':');
      if (parts.length != 2) return fallback;
      final h = int.tryParse(parts[0]);
      final m = int.tryParse(parts[1]);
      if (h == null || m == null) return fallback;
      return TimeOfDay(hour: h.clamp(0, 23), minute: m.clamp(0, 59));
    }

    String fmtTod(TimeOfDay t) =>
        '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

    const presetIntervals = [15, 30, 45, 60, 120, 180];

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) {
          final cs = Theme.of(ctx).colorScheme;
          return Padding(
            padding: EdgeInsets.only(
              bottom: MediaQuery.of(ctx).viewInsets.bottom,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 14, 8, 8),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          existing == null
                              ? 'নতুন রিমাইন্ডার'
                              : 'রিমাইন্ডার সম্পাদনা',
                          style: const TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      if (existing != null && !isDefaultReminderItem)
                        IconButton(
                          tooltip: 'মুছুন',
                          icon: Icon(Icons.delete_outline, color: cs.error),
                          onPressed: () {
                            vm.deleteReminder(existing.id);
                            Navigator.pop(ctx);
                          },
                        ),
                      IconButton(
                        icon: const Icon(Icons.close),
                        onPressed: () => Navigator.pop(ctx),
                      ),
                    ],
                  ),
                ),
                const Divider(height: 1),
                Flexible(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        TextField(
                          controller: titleCtrl,
                          readOnly: isDefaultReminderItem,
                          decoration: InputDecoration(
                            labelText: 'রিমাইন্ডারের নাম',
                            hintText: 'যেমন: দরুদ রিমাইন্ডার',
                            border: const OutlineInputBorder(),
                            helperText: isDefaultReminderItem
                                ? 'ডিফল্ট রিমাইন্ডারের নাম পরিবর্তন করা যায় না'
                                : null,
                            suffixIcon: isDefaultReminderItem
                                ? const Icon(Icons.lock_outline, size: 18)
                                : null,
                          ),
                        ),
                        const SizedBox(height: 16),
                        const Text(
                          'কতক্ষণ পরপর মনে করিয়ে দেবে (বিরতি)',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 8,
                          runSpacing: 6,
                          children: presetIntervals.map((mins) {
                            final selected = intervalMin == mins;
                            final label = mins < 60
                                ? '${toBnDigits(mins)} মি.'
                                : '${toBnDigits(mins ~/ 60)} ঘণ্টা';
                            return ChoiceChip(
                              label: Text(label),
                              selected: selected,
                              onSelected: (_) {
                                setModalState(() {
                                  intervalMin = mins;
                                  customMinCtrl.text = '$mins';
                                });
                              },
                            );
                          }).toList(),
                        ),
                        const SizedBox(height: 10),
                        TextField(
                          controller: customMinCtrl,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(
                            labelText: 'কাস্টম বিরতি (মিনিট, সর্বনিম্ন ৫)',
                            border: OutlineInputBorder(),
                            isDense: true,
                          ),
                          onChanged: (val) {
                            final parsed = int.tryParse(val.trim());
                            if (parsed != null && parsed >= 5) {
                              setModalState(() => intervalMin = parsed.clamp(5, 720));
                            }
                          },
                        ),
                        const SizedBox(height: 12),
                        OutlinedButton.icon(
                          icon: const Icon(Icons.play_circle_outline, size: 18),
                          label: Text(
                            startAt == null
                                ? 'দিনের প্রথম রিমাইন্ডারের সময়: অটো'
                                : 'দিনের প্রথম রিমাইন্ডারের সময়: ${formatTimeBn(startAt)}',
                          ),
                          onPressed: () async {
                            final picked = await showTimePicker(
                              context: ctx,
                              initialTime: parseTod(
                                startAt ?? '05:00',
                                const TimeOfDay(hour: 5, minute: 0),
                              ),
                            );
                            if (picked != null) {
                              setModalState(() => startAt = fmtTod(picked));
                            }
                          },
                        ),
                        if (startAt != null)
                          Align(
                            alignment: Alignment.centerLeft,
                            child: TextButton(
                              onPressed: () =>
                                  setModalState(() => startAt = null),
                              child: const Text('অটো করুন'),
                            ),
                          ),
                        const SizedBox(height: 4),
                        SwitchListTile(
                          contentPadding: EdgeInsets.zero,
                          title: const Text(
                            'নীরব সময়সীমা (বন্ধ থাকবে)',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          subtitle: const Text(
                            'এই সময়ের মধ্যে রিমাইন্ডার বাজবে না',
                            style: TextStyle(fontSize: 12),
                          ),
                          value: hasQuietRange,
                          onChanged: (v) =>
                              setModalState(() => hasQuietRange = v),
                        ),
                        if (hasQuietRange)
                          Row(
                            children: [
                              Expanded(
                                child: OutlinedButton.icon(
                                  icon: const Icon(Icons.bedtime_outlined,
                                      size: 18),
                                  label: Text('শুরু: ${formatTimeBn(stopFrom)}'),
                                  onPressed: () async {
                                    final picked = await showTimePicker(
                                      context: ctx,
                                      initialTime: parseTod(
                                        stopFrom,
                                        const TimeOfDay(hour: 22, minute: 0),
                                      ),
                                    );
                                    if (picked != null) {
                                      setModalState(
                                          () => stopFrom = fmtTod(picked));
                                    }
                                  },
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: OutlinedButton.icon(
                                  icon: const Icon(Icons.wb_sunny_outlined,
                                      size: 18),
                                  label: Text('শেষ: ${formatTimeBn(stopTo)}'),
                                  onPressed: () async {
                                    final picked = await showTimePicker(
                                      context: ctx,
                                      initialTime: parseTod(
                                        stopTo,
                                        const TimeOfDay(hour: 5, minute: 0),
                                      ),
                                    );
                                    if (picked != null) {
                                      setModalState(
                                          () => stopTo = fmtTod(picked));
                                    }
                                  },
                                ),
                              ),
                            ],
                          ),
                        const SizedBox(height: 16),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Text(
                              'রিমাইন্ডার সাউন্ড',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                TextButton.icon(
                                  onPressed: () => vm.previewSound(
                                    soundId: sound,
                                    soundUri: soundUri,
                                    audioStream: audioStream,
                                  ),
                                  icon: const Icon(Icons.volume_up_outlined,
                                      size: 18),
                                  label: const Text('সাউন্ড টেস্ট'),
                                ),
                                IconButton(
                                  tooltip: 'নোটিফিকেশন টেস্ট',
                                  icon: const Icon(
                                      Icons.notifications_active_outlined,
                                      size: 20),
                                  onPressed: () async {
                                    final name = titleCtrl.text.trim().isEmpty
                                        ? 'রিমাইন্ডার'
                                        : titleCtrl.text.trim();
                                    await vm.testReminderNotification(
                                      title: name,
                                      soundId: sound,
                                      soundUri: soundUri,
                                      audioStream: audioStream,
                                      displayMode: displayMode,
                                    );
                                  },
                                ),
                              ],
                            ),
                          ],
                        ),
                        Builder(
                          builder: (_) {
                            // Filter by the saved title when editing, so renaming a
                            // reminder never changes which sounds are offered.
                            final soundOptions = reminderSoundPresetsFor(
                              reminderId: existing?.id,
                              title: existing?.title ?? titleCtrl.text,
                              keepId: sound,
                            );
                            final activeSound =
                                soundOptions.any((s) => s.id == sound)
                                    ? sound
                                    : soundOptions.first.id;
                            return DropdownButtonFormField<String>(
                              key: ValueKey(
                                soundOptions.map((s) => s.id).join(','),
                              ),
                              initialValue: activeSound,
                              decoration: const InputDecoration(
                                border: OutlineInputBorder(),
                                isDense: true,
                              ),
                              items: soundOptions
                                  .map(
                                    (s) => DropdownMenuItem<String>(
                                      value: s.id,
                                      child: Text(s.label),
                                    ),
                                  )
                                  .toList(),
                          onChanged: (v) async {
                            if (v == null) return;
                            if (v != 'custom') {
                              setModalState(() => sound = v);
                              return;
                            }
                            final res = await FilePicker.platform.pickFiles(
                              type: FileType.audio,
                              withData: false,
                            );
                            final f = (res == null || res.files.isEmpty)
                                ? null
                                : res.files.first;
                            if (f == null || f.path == null) return;
                            final uri =
                                await vm.importCustomSound(f.path!, f.name);
                            if (uri == null) {
                              if (ctx.mounted) {
                                ScaffoldMessenger.of(ctx).showSnackBar(
                                  const SnackBar(
                                    content: Text(
                                        'সাউন্ড যোগ করা যায়নি (Android ১০ বা তার বেশি প্রয়োজন)'),
                                  ),
                                );
                              }
                              return;
                            }
                            setModalState(() {
                              sound = 'custom';
                              soundUri = uri;
                              soundName = f.name;
                            });
                          },
                        );
                          },
                        ),
                        if (sound == 'custom' && soundName != null)
                          Padding(
                            padding: const EdgeInsets.only(top: 6),
                            child: Row(
                              children: [
                                Icon(Icons.audio_file_outlined,
                                    size: 16, color: cs.primary),
                                const SizedBox(width: 6),
                                Expanded(
                                  child: Text(
                                    soundName!,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(fontSize: 12),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        const SizedBox(height: 16),
                        const Text(
                          'কোন ভলিউমে সাউন্ড বাজবে',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 8),
                        SegmentedButton<String>(
                          segments: const [
                            ButtonSegment<String>(
                              value: 'notification',
                              icon: Icon(Icons.notifications_outlined, size: 16),
                              label: Text('নোটিফিকেশন'),
                            ),
                            ButtonSegment<String>(
                              value: 'ring',
                              icon: Icon(Icons.ring_volume_outlined, size: 16),
                              label: Text('রিং সাউন্ড'),
                            ),
                          ],
                          selected: {audioStream},
                          onSelectionChanged: (sel) {
                            if (sel.isNotEmpty) {
                              setModalState(() => audioStream = sel.first);
                            }
                          },
                        ),
                        const SizedBox(height: 16),
                        const Text(
                          'রিমাইন্ডার দেখানোর ধরন',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 6),
                        SegmentedButton<String>(
                          segments: const [
                            ButtonSegment<String>(
                              value: 'panel',
                              icon: Icon(Icons.view_agenda_outlined, size: 16),
                              label: Text('নোটিফিকেশন প্যানেল'),
                            ),
                            ButtonSegment<String>(
                              value: 'popup',
                              icon: Icon(Icons.open_in_new, size: 16),
                              label: Text('স্ক্রিন পপআপ'),
                            ),
                          ],
                          selected: {displayMode},
                          onSelectionChanged: (sel) {
                            if (sel.isNotEmpty) {
                              setModalState(() => displayMode = sel.first);
                            }
                          },
                        ),
                        const SizedBox(height: 6),
                        Text(
                          displayMode == 'popup'
                              ? 'ফোন চালু থাকলে পপআপ এবং ঘুমে থাকলে স্ক্রিনের ওপর দেখাবে।'
                              : 'শুধু নোটিফিকেশন প্যানেলে দেখাবে (ব্যাটারি সাশ্রয়ী)।',
                          style: TextStyle(
                            fontSize: 11.5,
                            color: cs.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const Divider(height: 1),
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      onPressed: () {
                        final title = titleCtrl.text.trim();
                        if (title.isEmpty) return;
                        final parsedCustom =
                            int.tryParse(customMinCtrl.text.trim());
                        final finalMin =
                            (parsedCustom != null && parsedCustom >= 5)
                                ? parsedCustom.clamp(5, 720)
                                : intervalMin;

                        if (existing == null) {
                          vm.addReminder(
                            title: title,
                            intervalMin: finalMin,
                            stopFrom: hasQuietRange ? stopFrom : null,
                            stopTo: hasQuietRange ? stopTo : null,
                            sound: sound,
                            soundUri: soundUri,
                            soundName: soundName,
                            startAt: startAt,
                            audioStream: audioStream,
                            displayMode: displayMode,
                          );
                        } else {
                          vm.updateReminder(
                            existing.id,
                            title: title,
                            intervalMin: finalMin,
                            stopFrom: hasQuietRange ? stopFrom : null,
                            stopTo: hasQuietRange ? stopTo : null,
                            clearStopRange: !hasQuietRange,
                            sound: sound,
                            soundUri: soundUri,
                            soundName: soundName,
                            startAt: startAt,
                            clearStartAt: startAt == null,
                            audioStream: audioStream,
                            displayMode: displayMode,
                          );
                        }
                        Navigator.pop(ctx);
                      },
                      child: Text(
                        existing == null ? 'যোগ করুন' : 'সংরক্ষণ করুন',
                      ),
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Future<void> _showDebugScheduleDialog(BuildContext context) async {
    final res = await vm.scheduleDebugNotification(
      delay: const Duration(minutes: 1),
    );
    final pending = await vm.getPendingNotifications();
    if (!context.mounted) return;
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('সিডিউল ডিবাগ ও পেন্ডিং'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                res.isExactAndComplete
                    ? '১ মিনিট পরের টেস্ট নোটিফিকেশন Exact মোডে সিডিউল হয়েছে।'
                    : res.usedInexactFallback
                        ? 'সতর্কতা: Exact Alarm অনুমতি না থাকায় ইন-এক্স্যাক্ট মোডে সিডিউল হয়েছে (দেরিতে আসতে পারে)।'
                        : 'সিডিউল ব্যর্থ হয়েছে: ${res.errors.join(', ')}',
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 10),
              Text('মোট পেন্ডিং নোটিফিকেশন: ${toBnDigits(pending.length)}টি'),
              const SizedBox(height: 6),
              for (final p in pending.take(8))
                Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Text(
                    '• [${p.id}] ${p.title ?? ''}: ${p.body ?? ''}',
                    style: const TextStyle(fontSize: 12),
                  ),
                ),
              if (pending.length > 8)
                Text(
                  '...এবং আরও ${toBnDigits(pending.length - 8)}টি',
                  style: const TextStyle(fontSize: 12),
                ),
            ],
          ),
        ),
        actions: [
          if (res.usedInexactFallback)
            TextButton(
              onPressed: () {
                Navigator.pop(ctx);
                vm.requestExactAlarmsPermission();
              },
              child: const Text('Exact Alarm সেটিংস'),
            ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('ঠিক আছে'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final reminders = vm.cfg.reminders;

    return Scaffold(
      appBar: AppBar(
        title: const Text('রিমাইন্ডার'),
        actions: [
          IconButton(
            tooltip: '১ মি. টেস্ট ও পেন্ডিং',
            icon: const Icon(Icons.bug_report_outlined),
            onPressed: () => _showDebugScheduleDialog(context),
          ),
          IconButton(
            tooltip: 'নতুন রিমাইন্ডার',
            icon: const Icon(Icons.add),
            onPressed: () => _openReminderEditor(context),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _openReminderEditor(context),
        icon: const Icon(Icons.add),
        label: const Text('নতুন রিমাইন্ডার'),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(12, 12, 12, 92),
        children: [
          _ReminderHealthCard(vm: vm),
          if (!vm.cfg.ntf)
            Card(
              color: cs.errorContainer,
              margin: const EdgeInsets.only(bottom: 12),
              child: ListTile(
                leading: Icon(Icons.notifications_off, color: cs.onErrorContainer),
                title: Text(
                  'নোটিফিকেশন সেটিংস থেকে বন্ধ আছে',
                  style: TextStyle(
                    color: cs.onErrorContainer,
                    fontWeight: FontWeight.w700,
                    fontSize: 13,
                  ),
                ),
                subtitle: Text(
                  'রিমাইন্ডার পেতে সেটিংস থেকে নোটিফিকেশন চালু করুন।',
                  style: TextStyle(color: cs.onErrorContainer, fontSize: 12),
                ),
              ),
            ),
          if (vm.cfg.ntf && vm.notificationSync?.usedInexactFallback == true)
            Card(
              color: cs.errorContainer,
              margin: const EdgeInsets.only(bottom: 12),
              child: ListTile(
                leading: Icon(Icons.alarm_off_outlined,
                    color: cs.onErrorContainer),
                title: Text(
                  'Exact Alarm অনুমতি বন্ধ আছে',
                  style: TextStyle(
                    color: cs.onErrorContainer,
                    fontWeight: FontWeight.w700,
                    fontSize: 13,
                  ),
                ),
                subtitle: Text(
                  'রিমাইন্ডার দেরিতে আসতে পারে। সঠিক সময়ে পেতে সেটিংস থেকে অনুমতি দিন।',
                  style: TextStyle(color: cs.onErrorContainer, fontSize: 12),
                ),
                trailing: TextButton(
                  onPressed: vm.requestExactAlarmsPermission,
                  child: const Text('সেটিংস'),
                ),
              ),
            ),
          for (final r in reminders)
            Card(
              margin: const EdgeInsets.only(bottom: 10),
              child: InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: () => _openReminderEditor(context, existing: r),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(14, 12, 10, 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(
                            r.enabled
                                ? Icons.notifications_active
                                : Icons.notifications_none,
                            color: r.enabled ? cs.primary : cs.onSurfaceVariant,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              r.title,
                              style: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          Switch(
                            value: r.enabled,
                            onChanged: (v) =>
                                vm.updateReminder(r.id, enabled: v),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        children: [
                          _InfoChip(
                            icon: Icons.timer_outlined,
                            label: _formatInterval(r.intervalMin),
                          ),
                          if (r.stopFrom != null && r.stopTo != null)
                            _InfoChip(
                              icon: Icons.bedtime_outlined,
                              label:
                                  'বন্ধ: ${formatTimeBn(r.stopFrom)} - ${formatTimeBn(r.stopTo)}',
                            ),
                          _InfoChip(
                            icon: Icons.music_note_outlined,
                            label: (r.sound == 'custom' && r.soundName != null)
                                ? r.soundName!
                                : reminderSoundLabel(r.sound),
                          ),
                          _InfoChip(
                            icon: r.audioStream == 'ring'
                                ? Icons.ring_volume_outlined
                                : Icons.notifications_outlined,
                            label: r.audioStream == 'ring'
                                ? 'রিং সাউন্ড'
                                : 'নোটিফিকেশন সাউন্ড',
                          ),
                          _InfoChip(
                            icon: r.displayMode == 'popup'
                                ? Icons.open_in_new
                                : Icons.view_agenda_outlined,
                            label: r.displayMode == 'popup'
                                ? 'স্ক্রিন পপআপ'
                                : 'প্যানেল',
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _InfoChip extends StatelessWidget {
  const _InfoChip({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: cs.surfaceContainerHighest.withValues(alpha: 0.55),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: cs.onSurfaceVariant),
          const SizedBox(width: 4),
          Text(
            label,
            style: TextStyle(fontSize: 11.5, color: cs.onSurfaceVariant),
          ),
        ],
      ),
    );
  }
}


/// Shows the things that decide whether reminders can fire while the app is
/// closed, with one-tap fixes.
class _ReminderHealthCard extends StatefulWidget {
  const _ReminderHealthCard({required this.vm});

  final PlannerViewModel vm;

  @override
  State<_ReminderHealthCard> createState() => _ReminderHealthCardState();
}

class _ReminderHealthCardState extends State<_ReminderHealthCard>
    with WidgetsBindingObserver {
  ReminderHealth? _h;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _load();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _load();
  }

  Future<void> _load() async {
    final h = await widget.vm.reminderHealth();
    if (mounted) setState(() => _h = h);
  }

  Future<void> _resync() async {
    setState(() => _busy = true);
    await widget.vm.resyncNotifications();
    await _load();
    if (mounted) setState(() => _busy = false);
  }

  Widget _row(
    ColorScheme cs, {
    required bool ok,
    required String text,
    String? action,
    VoidCallback? onAction,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        children: [
          Icon(
            ok ? Icons.check_circle : Icons.error_outline,
            size: 18,
            color: ok ? Colors.green : cs.error,
          ),
          const SizedBox(width: 8),
          Expanded(child: Text(text, style: const TextStyle(fontSize: 12.5))),
          if (!ok && action != null)
            TextButton(onPressed: onAction, child: Text(action)),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final h = _h;
    if (h == null) return const SizedBox.shrink();
    final allOk = h.notificationsAllowed &&
        h.exactAlarmsAllowed &&
        h.batteryUnrestricted;
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 10, 8, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(allOk ? Icons.verified_outlined : Icons.warning_amber,
                    size: 18, color: allOk ? Colors.green : cs.error),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    allOk
                        ? 'রিমাইন্ডার প্রস্তুত'
                        : 'রিমাইন্ডার ঠিকমতো না-ও আসতে পারে',
                    style: const TextStyle(
                        fontWeight: FontWeight.w700, fontSize: 13.5),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            _row(
              cs,
              ok: h.notificationsAllowed,
              text: 'নোটিফিকেশন অনুমতি',
              action: 'অনুমতি দিন',
              onAction: () async {
                await widget.vm.requestNotificationPermission();
                _load();
              },
            ),
            _row(
              cs,
              ok: h.exactAlarmsAllowed,
              text: 'সঠিক সময়ে অ্যালার্ম (Alarms & reminders)',
              action: 'চালু করুন',
              onAction: () async {
                await widget.vm.requestExactAlarmsPermission();
                _load();
              },
            ),
            _row(
              cs,
              ok: h.batteryUnrestricted,
              text: 'ব্যাটারি অপ্টিমাইজেশন বন্ধ',
              action: 'বন্ধ করুন',
              onAction: () => widget.vm.openBatteryOptimizationSettings(),
            ),
            Row(
              children: [
                Expanded(
                  child: Text(
                    h.nextReminder == null
                        ? 'কোনো রিমাইন্ডার সিডিউল হয়নি'
                        : 'পরবর্তী রিমাইন্ডার: ${toBnDigits(h.nextReminder!.hour.toString().padLeft(2, '0'))}:${toBnDigits(h.nextReminder!.minute.toString().padLeft(2, '0'))} • সক্রিয় ${toBnDigits(h.pendingReminderAlarms)}টি',
                    style: TextStyle(
                        fontSize: 12, color: cs.onSurfaceVariant),
                  ),
                ),
                TextButton.icon(
                  onPressed: _busy ? null : _resync,
                  icon: const Icon(Icons.refresh, size: 16),
                  label: const Text('রি-সিডিউল'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
