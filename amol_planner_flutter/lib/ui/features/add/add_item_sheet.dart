import 'package:flutter/material.dart';

import '../../../domain/constants.dart';
import '../../../domain/models.dart';
import '../../core/planner_vm.dart';
import '../tracker/category_manager.dart';

class AddItemSheet extends StatefulWidget {
  const AddItemSheet({super.key, required this.vm});

  final PlannerViewModel vm;

  @override
  State<AddItemSheet> createState() => _AddItemSheetState();
}

class _AddItemSheetState extends State<AddItemSheet> {
  final _nameCtrl = TextEditingController();
  final _newCatCtrl = TextEditingController();
  bool _isCal = true;
  String? _selectedCat;
  final List<int> _mo = [];
  final List<int> _dw = [];
  String _from = '';
  String _to = '';
  final List<String> _dates = [];
  TimeOfDay? _time;
  bool _notify = true;

  @override
  void initState() {
    super.initState();
    final cats = widget.vm.cfg.cats;
    _selectedCat = cats.isNotEmpty ? cats.first.n : '__new__';
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _newCatCtrl.dispose();
    super.dispose();
  }

  String _fmtTime(TimeOfDay t) =>
      '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

  Future<void> _pickDateRange(bool isStart) async {
    final now = DateTime.now();
    final res = await showDatePicker(
      context: context,
      initialDate: now,
      firstDate: DateTime(2020),
      lastDate: DateTime(2035),
    );
    if (res == null) return;
    setState(() {
      if (isStart) {
        _from = formatIso(res);
      } else {
        _to = formatIso(res);
      }
    });
  }

  Future<void> _addSpecificDate() async {
    final res = await showDatePicker(
      context: context,
      initialDate: widget.vm.selectedDaily,
      firstDate: DateTime(2020),
      lastDate: DateTime(2035),
    );
    if (res == null) return;
    final iso = formatIso(res);
    if (!_dates.contains(iso)) {
      setState(() {
        _dates.add(iso);
        _dates.sort();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final vm = widget.vm;
    final cs = Theme.of(context).colorScheme;
    final year = vm.viewYear;
    final cats = vm.cfg.cats;

    final matched = matchScheduleDates(
      dw: _dw,
      mo: _mo,
      from: _from,
      to: _to,
      dates: _dates,
      year: year,
    );
    final lines = _nameCtrl.text
        .split('\n')
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toList();
    final nNames = lines.isEmpty ? 1 : lines.length;

    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.86,
      minChildSize: 0.55,
      maxChildSize: 0.96,
      builder: (ctx, scrollCtrl) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.of(ctx).viewInsets.bottom),
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(
                    child: Container(
                      width: 36,
                      height: 4,
                      margin: const EdgeInsets.only(bottom: 10),
                      decoration: BoxDecoration(
                        color: cs.outlineVariant,
                        borderRadius: BorderRadius.circular(99),
                      ),
                    ),
                  ),
                  const Text(
                    'নতুন যোগ করুন',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
                  ),
                ],
              ),
            ),
            Expanded(
              child: ListView(
                controller: scrollCtrl,
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
                children: [
                  SegmentedButton<bool>(
              segments: const [
                ButtonSegment(value: true, label: Text('ক্যালেন্ডারের কাজ')),
                ButtonSegment(value: false, label: Text('অভ্যাস (ট্র্যাকার)')),
              ],
              selected: {_isCal},
              onSelectionChanged: (s) => setState(() => _isCal = s.first),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _nameCtrl,
              maxLines: 3,
              minLines: 1,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                labelText: _isCal
                    ? 'কাজের নাম (প্রতি লাইনে একটি)'
                    : 'অভ্যাসের নাম (প্রতি লাইনে একটি)',
              ),
            ),
            if (!_isCal) ...[
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: DropdownButtonFormField<String>(
                      initialValue: cats.any((c) => c.n == _selectedCat)
                          ? _selectedCat
                          : '__new__',
                      decoration: const InputDecoration(labelText: 'ক্যাটাগরি'),
                      items: [
                        for (final c in cats)
                          DropdownMenuItem(value: c.n, child: Text(c.n)),
                        const DropdownMenuItem(
                          value: '__new__',
                          child: Text('+ নতুন ক্যাটাগরি...'),
                        ),
                      ],
                      onChanged: (v) => setState(() => _selectedCat = v),
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton.outlined(
                    tooltip: 'ক্যাটাগরি ম্যানেজার',
                    onPressed: () async {
                      await showCategoryManagerDialog(context, vm);
                      setState(() {
                        if (vm.cfg.cats.isNotEmpty &&
                            !vm.cfg.cats.any((c) => c.n == _selectedCat)) {
                          _selectedCat = vm.cfg.cats.first.n;
                        }
                      });
                    },
                    icon: const Icon(Icons.folder_open),
                  ),
                ],
              ),
              if (_selectedCat == '__new__') ...[
                const SizedBox(height: 8),
                TextField(
                  controller: _newCatCtrl,
                  decoration: const InputDecoration(
                    labelText: 'নতুন ক্যাটাগরির নাম',
                  ),
                ),
              ],
            ],
            const SizedBox(height: 14),
            const Text(
              'কোন কোন মাসে (কিছু না বাছলে সব মাস)',
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                ChoiceChip(
                  label: const Text('সব মাস'),
                  selected: _mo.isEmpty,
                  onSelected: (_) => setState(() => _mo.clear()),
                ),
                for (var i = 0; i < 12; i++)
                  FilterChip(
                    label: Text(msh[i]),
                    selected: _mo.contains(i),
                    onSelected: (on) => setState(() {
                      if (on) {
                        _mo.add(i);
                      } else {
                        _mo.remove(i);
                      }
                    }),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            const Text(
              'কোন কোন বারে (কিছু না বাছলে প্রতিদিন)',
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                ChoiceChip(
                  label: const Text('প্রতিদিন'),
                  selected: _dw.isEmpty,
                  onSelected: (_) => setState(() => _dw.clear()),
                ),
                for (var w = 0; w < 7; w++)
                  FilterChip(
                    label: Text(df[w]),
                    selected: _dw.contains(w),
                    onSelected: (on) => setState(() {
                      if (on) {
                        _dw.add(w);
                      } else {
                        _dw.remove(w);
                      }
                    }),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            const Text(
              'তারিখের রেঞ্জ (ঐচ্ছিক)',
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 6),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => _pickDateRange(true),
                    icon: const Icon(Icons.date_range, size: 16),
                    label: Text(_from.isEmpty ? 'শুরু তারিখ' : _from),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => _pickDateRange(false),
                    icon: const Icon(Icons.date_range, size: 16),
                    label: Text(_to.isEmpty ? 'শেষ তারিখ' : _to),
                  ),
                ),
                if (_from.isNotEmpty || _to.isNotEmpty)
                  IconButton(
                    icon: const Icon(Icons.clear, size: 18),
                    onPressed: () => setState(() {
                      _from = '';
                      _to = '';
                    }),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                const Expanded(
                  child: Text(
                    'নির্দিষ্ট তারিখ (ঐচ্ছিক)',
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                  ),
                ),
                OutlinedButton.icon(
                  onPressed: _addSpecificDate,
                  icon: const Icon(Icons.add, size: 16),
                  label: const Text('তারিখ যোগ'),
                ),
              ],
            ),
            if (_dates.isNotEmpty) ...[
              const SizedBox(height: 6),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final dt in _dates)
                    InputChip(
                      label: Text(dt),
                      onDeleted: () => setState(() => _dates.remove(dt)),
                    ),
                ],
              ),
            ],
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () async {
                      final res = await showTimePicker(
                        context: context,
                        initialTime: _time ?? TimeOfDay.now(),
                      );
                      if (res != null) setState(() => _time = res);
                    },
                    icon: const Icon(Icons.access_time, size: 17),
                    label: Text(
                      _time == null
                          ? 'সময় (ঐচ্ছিক)'
                          : formatTimeBn(_fmtTime(_time!)),
                    ),
                  ),
                ),
                if (_time != null)
                  IconButton(
                    icon: const Icon(Icons.clear, size: 18),
                    onPressed: () => setState(() => _time = null),
                  ),
              ],
            ),
                  if (_time != null)
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('নির্ধারিত সময়ে পুশ নোটিফিকেশন'),
                      value: _notify,
                      onChanged: (v) => setState(() => _notify = v),
                    ),
                ],
              ),
            ),
            SafeArea(
              top: false,
              child: Container(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                decoration: BoxDecoration(
                  color: cs.surface,
                  border: Border(top: BorderSide(color: cs.outlineVariant)),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: cs.surfaceContainerLow,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        _isCal
                            ? '${toBnDigits(matched.length)}টি তারিখে ${toBnDigits(nNames)}টি কাজ যোগ হবে।'
                            : 'এই সময়সূচিতে ${toBnDigits(matched.where((x) => x.y == year).length)} দিনের জন্য টিকের ঘর থাকবে।',
                        style: TextStyle(
                          fontSize: 12.5,
                          color: cs.onSurfaceVariant,
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    FilledButton(
                      onPressed: () {
                        if (lines.isEmpty) return;
                        final tm = _time != null ? _fmtTime(_time!) : null;
                        if (_isCal) {
                          if (matched.isEmpty) return;
                          vm.addCalTasksScheduled(
                            names: lines,
                            dates: matched,
                            tm: tm,
                            ntf: _notify,
                          );
                        } else {
                          final catName = _selectedCat == '__new__'
                              ? (_newCatCtrl.text.trim().isEmpty
                                  ? 'সাধারণ'
                                  : _newCatCtrl.text.trim())
                              : (_selectedCat ?? 'সাধারণ');
                          for (final nm in lines) {
                            vm.addHabit(
                              catName,
                              nm,
                              dw: _dw,
                              mo: _mo,
                              from: _from,
                              to: _to,
                              dates: _dates,
                              tm: tm,
                              ntf: _time != null ? _notify : null,
                            );
                          }
                        }
                        Navigator.pop(ctx);
                      },
                      child: const Text('যোগ করুন'),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
