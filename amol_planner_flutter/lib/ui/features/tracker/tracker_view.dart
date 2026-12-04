import 'package:flutter/material.dart';

import '../../../data/services/pdf_export_service.dart';
import '../../../domain/constants.dart';
import '../../../domain/models.dart';
import '../../core/planner_vm.dart';
import 'category_manager.dart';

class TrackerView extends StatefulWidget {
  const TrackerView({super.key, required this.vm});

  final PlannerViewModel vm;

  @override
  State<TrackerView> createState() => _TrackerViewState();
}

class _TrackerViewState extends State<TrackerView> {
  bool _showReport = false;
  final List<ScrollController> _hControllers = [];
  bool _syncingScroll = false;
  double _lastOffset = 0;

  @override
  void dispose() {
    for (final c in _hControllers) {
      c.dispose();
    }
    super.dispose();
  }

  ScrollController _controllerAt(int idx) {
    while (_hControllers.length <= idx) {
      final ctrl = ScrollController(initialScrollOffset: _lastOffset);
      ctrl.addListener(() {
        if (_syncingScroll || !ctrl.hasClients) return;
        _syncingScroll = true;
        _lastOffset = ctrl.offset;
        for (final other in _hControllers) {
          if (other != ctrl && other.hasClients) {
            final max = other.position.maxScrollExtent;
            final target = _lastOffset.clamp(0.0, max);
            if ((other.offset - target).abs() > 0.5) {
              other.jumpTo(target);
            }
          }
        }
        _syncingScroll = false;
      });
      _hControllers.add(ctrl);
    }
    return _hControllers[idx];
  }

  Future<void> _addHabitToCategory(String catName) async {
    final ctrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (dCtx) => AlertDialog(
        title: Text('$catName — নতুন অভ্যাস'),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          decoration: const InputDecoration(hintText: 'অভ্যাসের নাম লিখুন...'),
          onSubmitted: (_) => Navigator.pop(dCtx, true),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dCtx, false),
            child: const Text('বাতিল'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dCtx, true),
            child: const Text('যোগ করুন'),
          ),
        ],
      ),
    );
    if (ok == true && ctrl.text.trim().isNotEmpty) {
      widget.vm.addHabit(catName, ctrl.text);
    }
  }

  Future<void> _showHabitActions(Habit h, String catName) async {
    final vm = widget.vm;
    await showModalBottomSheet<void>(
      context: context,
      builder: (ctx) => ListenableBuilder(
        listenable: vm,
        builder: (ctx, _) {
          final cs = Theme.of(ctx).colorScheme;
          return SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    h.n,
                    style: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  Text(
                    catName,
                    style: TextStyle(fontSize: 13, color: cs.onSurfaceVariant),
                  ),
                  const Divider(height: 20),
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(
                      h.ntf == true
                          ? Icons.notifications_active
                          : Icons.notifications_none,
                      color: h.ntf == true ? cs.primary : null,
                    ),
                    title: const Text('রিমাইন্ডার নোটিফিকেশন'),
                    subtitle: Text(
                      h.ntf == true && h.tm != null
                          ? 'প্রতিদিন ${formatTimeBn(h.tm)}'
                          : 'বন্ধ আছে',
                    ),
                    trailing: Switch(
                      value: h.ntf == true,
                      onChanged: (on) async {
                        if (!on) {
                          vm.updateHabitNotification(h.id, clearTime: true);
                          return;
                        }
                        final picked = await showTimePicker(
                          context: ctx,
                          initialTime: TimeOfDay.now(),
                        );
                        if (picked != null) {
                          final tm =
                              '${picked.hour.toString().padLeft(2, '0')}:${picked.minute.toString().padLeft(2, '0')}';
                          vm.updateHabitNotification(h.id, ntf: true, tm: tm);
                        }
                      },
                    ),
                  ),
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(Icons.delete_outline, color: cs.error),
                    title: Text(
                      'অভ্যাস মুছুন',
                      style: TextStyle(color: cs.error),
                    ),
                    onTap: () {
                      vm.deleteHabit(h.id);
                      Navigator.pop(ctx);
                    },
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Future<void> _downloadPdf(int y, int m0) async {
    final vm = widget.vm;
    await showModalBottomSheet<void>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'PDF ডাউনলোড (ওয়েব ফরম্যাট)',
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 10),
              ListTile(
                leading: const Icon(Icons.checklist),
                title: Text('${mb[m0]} ${toBnDigits(y)} · অভ্যাস ট্র্যাকার'),
                onTap: () {
                  Navigator.pop(ctx);
                  PdfExportService.shareHabitPdf(
                    y: y,
                    m0: m0,
                    cfg: vm.cfg,
                    mState: vm.monthOf(y, m0),
                    cats: vm.catsOf(y, m0),
                  );
                },
              ),
              ListTile(
                leading: const Icon(Icons.calendar_month),
                title: Text('${mb[m0]} ${toBnDigits(y)} · ক্যালেন্ডার'),
                onTap: () {
                  Navigator.pop(ctx);
                  PdfExportService.shareCalendarPdf(
                    y: y,
                    m0: m0,
                    cfg: vm.cfg,
                    calState: vm.calOf(y, m0),
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final vm = widget.vm;
    final cs = Theme.of(context).colorScheme;
    final y = vm.viewYear;
    final m0 = vm.viewMonth0;
    final nDays = daysInMonth(y, m0);
    final mState = vm.monthOf(y, m0);
    final cats = vm.catsOf(y, m0);

    final now = DateTime.now();
    final anchorDay = (y == now.year && m0 == now.month - 1) ? now.day : nDays;
    // Current/anchor day at left, previous days scrollable to right
    final allDays = <int>[for (var d = anchorDay; d >= 1; d--) d];

    var ctrlIdx = 0;
    final headerCtrl = _controllerAt(ctrlIdx++);

    return ListView(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 88),
      children: [
        // Month switcher + Report + Category Manager + PDF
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
                onPressed: () => vm.shiftMonth(-1),
                icon: const Icon(Icons.chevron_left),
                visualDensity: VisualDensity.compact,
              ),
              Expanded(
                child: Text(
                  '${mb[m0]} ${toBnDigits(y)}',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 15.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              IconButton(
                onPressed: () => vm.shiftMonth(1),
                icon: const Icon(Icons.chevron_right),
                visualDensity: VisualDensity.compact,
              ),
              IconButton(
                tooltip: 'গ্রাফ রিপোর্ট',
                isSelected: _showReport,
                icon: Icon(
                  Icons.bar_chart_rounded,
                  color: _showReport ? cs.primary : null,
                ),
                onPressed: () => setState(() => _showReport = !_showReport),
              ),
              IconButton(
                tooltip: 'ক্যাটাগরি ম্যানেজার',
                icon: const Icon(Icons.folder_open_outlined),
                onPressed: () => showCategoryManagerDialog(context, vm),
              ),
              IconButton(
                tooltip: 'PDF ডাউনলোড',
                icon: const Icon(Icons.picture_as_pdf_outlined),
                onPressed: () => _downloadPdf(y, m0),
              ),
            ],
          ),
        ),
        const SizedBox(height: 8),

        if (_showReport) ...[
          _TrackerReportCard(
            y: y,
            m0: m0,
            anchorDay: anchorDay,
            mState: mState,
            cats: cats,
          ),
          const SizedBox(height: 10),
        ],

        // Scrollable Day Column Header (synced with rows below)
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 4, 8, 4),
          child: Row(
            children: [
              const SizedBox(
                width: 152,
                child: Text(
                  'অভ্যাস (← আগের দিন)',
                  style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700),
                ),
              ),
              Expanded(
                child: SingleChildScrollView(
                  controller: headerCtrl,
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      for (final d in allDays)
                        SizedBox(
                          width: 36,
                          child: Column(
                            children: [
                              Text(
                                df[jsWeekday(DateTime(y, m0 + 1, d))],
                                style: TextStyle(
                                  fontSize: 10,
                                  color: cs.onSurfaceVariant,
                                ),
                              ),
                              Text(
                                toBnDigits(d),
                                style: TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w700,
                                  color: d == anchorDay
                                      ? cs.primary
                                      : cs.onSurface,
                                ),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),

        // Loop-style minimal rows grouped by category
        for (final cat in cats)
          Builder(
            builder: (context) {
              final visible = cat.h
                  .where((h) => isHabitVisibleInMonth(h, y, m0))
                  .toList();
              final cardCtrl = _controllerAt(ctrlIdx++);
              return Card(
                margin: const EdgeInsets.only(bottom: 8),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(12, 6, 8, 8),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Row(
                              children: [
                                Flexible(
                                  child: Text(
                                    cat.n,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w700,
                                      color: cs.primary,
                                    ),
                                  ),
                                ),
                                if (cat.ntf == true && cat.tm != null) ...[
                                  const SizedBox(width: 6),
                                  Icon(
                                    Icons.notifications_active,
                                    size: 13,
                                    color: cs.primary,
                                  ),
                                  const SizedBox(width: 2),
                                  Text(
                                    formatTimeBn(cat.tm),
                                    style: TextStyle(
                                      fontSize: 11,
                                      color: cs.primary,
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                          IconButton(
                            tooltip: '${cat.n}-এ অভ্যাস যোগ করুন',
                            visualDensity: VisualDensity.compact,
                            padding: EdgeInsets.zero,
                            constraints: const BoxConstraints(
                              minWidth: 32,
                              minHeight: 32,
                            ),
                            icon: Icon(Icons.add, size: 19, color: cs.primary),
                            onPressed: () => _addHabitToCategory(cat.n),
                          ),
                        ],
                      ),
                      if (visible.isNotEmpty) ...[
                        const Divider(height: 8),
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // Fixed left column: score ring + habit names
                            SizedBox(
                              width: 140,
                              child: Column(
                                children: [
                                  for (final h in visible)
                                    Builder(
                                      builder: (context) {
                                        final checked =
                                            mState.c[h.id] ?? const [];
                                        var schedCount = 0;
                                        var doneCount = 0;
                                        for (var d = 1; d <= nDays; d++) {
                                          if (isHabitScheduled(h, m0, d, y)) {
                                            schedCount++;
                                            if (checked.contains(d)) {
                                              doneCount++;
                                            }
                                          }
                                        }
                                        final score = schedCount == 0
                                            ? 0.0
                                            : doneCount / schedCount;
                                        return SizedBox(
                                          height: 36,
                                          child: InkWell(
                                            onTap: () =>
                                                _showHabitActions(h, cat.n),
                                            child: Row(
                                              children: [
                                                SizedBox(
                                                  width: 18,
                                                  height: 18,
                                                  child:
                                                      CircularProgressIndicator(
                                                    value: score,
                                                    strokeWidth: 2.8,
                                                    backgroundColor: cs
                                                        .surfaceContainerHighest,
                                                  ),
                                                ),
                                                const SizedBox(width: 7),
                                                Expanded(
                                                  child: Text(
                                                    h.n,
                                                    maxLines: 1,
                                                    overflow:
                                                        TextOverflow.ellipsis,
                                                    style: const TextStyle(
                                                      fontSize: 13.5,
                                                      fontWeight:
                                                          FontWeight.w500,
                                                    ),
                                                  ),
                                                ),
                                                if (h.ntf == true)
                                                  Icon(
                                                    Icons.notifications_active,
                                                    size: 12,
                                                    color: cs.primary,
                                                  ),
                                              ],
                                            ),
                                          ),
                                        );
                                      },
                                    ),
                                ],
                              ),
                            ),
                            // Scrollable right day-columns
                            Expanded(
                              child: SingleChildScrollView(
                                controller: cardCtrl,
                                scrollDirection: Axis.horizontal,
                                child: Column(
                                  children: [
                                    for (final h in visible)
                                      Builder(
                                        builder: (context) {
                                          final checked =
                                              mState.c[h.id] ?? const [];
                                          return SizedBox(
                                            height: 36,
                                            child: Row(
                                              children: [
                                                for (final d in allDays)
                                                  SizedBox(
                                                    width: 36,
                                                    height: 34,
                                                    child: isHabitScheduled(
                                                            h, m0, d, y)
                                                        ? IconButton(
                                                            padding:
                                                                EdgeInsets.zero,
                                                            visualDensity:
                                                                VisualDensity
                                                                    .compact,
                                                            onPressed: () =>
                                                                vm.toggleHabit(
                                                              y,
                                                              m0,
                                                              h.id,
                                                              d,
                                                              !checked
                                                                  .contains(d),
                                                            ),
                                                            icon: Icon(
                                                              checked.contains(
                                                                      d)
                                                                  ? Icons
                                                                      .check_rounded
                                                                  : Icons
                                                                      .close_rounded,
                                                              size: checked
                                                                      .contains(
                                                                          d)
                                                                  ? 19
                                                                  : 13,
                                                              color: checked
                                                                      .contains(
                                                                          d)
                                                                  ? cs.primary
                                                                  : cs
                                                                      .outlineVariant,
                                                            ),
                                                          )
                                                        : Center(
                                                            child: Text(
                                                              '·',
                                                              style: TextStyle(
                                                                color: cs
                                                                    .outlineVariant,
                                                              ),
                                                            ),
                                                          ),
                                                  ),
                                              ],
                                            ),
                                          );
                                        },
                                      ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
              );
            },
          ),
      ],
    );
  }
}

class _TrackerReportCard extends StatelessWidget {
  const _TrackerReportCard({
    required this.y,
    required this.m0,
    required this.anchorDay,
    required this.mState,
    required this.cats,
  });

  final int y;
  final int m0;
  final int anchorDay;
  final MonthState mState;
  final List<CategoryGroup> cats;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final start = (anchorDay - 13).clamp(1, anchorDay);
    final dayValues = <({int d, double ratio})>[];

    for (var d = start; d <= anchorDay; d++) {
      var tot = 0;
      var done = 0;
      for (final cat in cats) {
        for (final h in cat.h) {
          if (isHabitScheduled(h, m0, d, y)) {
            tot++;
            if ((mState.c[h.id] ?? const []).contains(d)) done++;
          }
        }
      }
      dayValues.add((d: d, ratio: tot == 0 ? 0.0 : done / tot));
    }

    final avgPct = dayValues.isEmpty
        ? 0
        : ((dayValues.map((e) => e.ratio).reduce((a, b) => a + b) /
                    dayValues.length) *
                100)
            .round();

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.insights, size: 18, color: cs.primary),
                const SizedBox(width: 6),
                const Expanded(
                  child: Text(
                    'অগ্রগতির গ্রাফ (শেষ ১৪ দিন)',
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                  ),
                ),
                Text(
                  'গড় ${toBnDigits(avgPct)}%',
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    color: cs.primary,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            SizedBox(
              height: 110,
              width: double.infinity,
              child: CustomPaint(
                painter: _BarChartPainter(
                  values: dayValues.map((e) => e.ratio).toList(),
                  barColor: cs.primary,
                  trackColor: cs.surfaceContainerHighest,
                ),
              ),
            ),
            const SizedBox(height: 6),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                for (final item in dayValues)
                  Text(
                    toBnDigits(item.d),
                    style: TextStyle(fontSize: 9.5, color: cs.onSurfaceVariant),
                  ),
              ],
            ),
            const Divider(height: 20),
            const Text(
              'ক্যাটাগরি অনুযায়ী হার',
              style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 8),
            for (final cat in cats)
              Builder(
                builder: (context) {
                  var tot = 0;
                  var done = 0;
                  for (var d = 1; d <= anchorDay; d++) {
                    for (final h in cat.h) {
                      if (isHabitScheduled(h, m0, d, y)) {
                        tot++;
                        if ((mState.c[h.id] ?? const []).contains(d)) done++;
                      }
                    }
                  }
                  if (tot == 0) return const SizedBox.shrink();
                  final r = done / tot;
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: Row(
                      children: [
                        SizedBox(
                          width: 96,
                          child: Text(
                            cat.n,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 12.5),
                          ),
                        ),
                        Expanded(
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(4),
                            child: LinearProgressIndicator(
                              value: r,
                              minHeight: 7,
                              backgroundColor: cs.surfaceContainerHighest,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        SizedBox(
                          width: 36,
                          child: Text(
                            '${toBnDigits((r * 100).round())}%',
                            textAlign: TextAlign.end,
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: cs.primary,
                            ),
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
          ],
        ),
      ),
    );
  }
}

class _BarChartPainter extends CustomPainter {
  _BarChartPainter({
    required this.values,
    required this.barColor,
    required this.trackColor,
  });

  final List<double> values;
  final Color barColor;
  final Color trackColor;

  @override
  void paint(Canvas canvas, Size size) {
    if (values.isEmpty) return;
    final n = values.length;
    final slotW = size.width / n;
    final barW = (slotW * 0.56).clamp(4.0, 18.0);
    final trackPaint = Paint()..color = trackColor;
    final barPaint = Paint()..color = barColor;

    for (var i = 0; i < n; i++) {
      final x = i * slotW + (slotW - barW) / 2;
      final trackRect = RRect.fromRectAndRadius(
        Rect.fromLTWH(x, 0, barW, size.height),
        const Radius.circular(4),
      );
      canvas.drawRRect(trackRect, trackPaint);

      final h = (values[i].clamp(0.0, 1.0)) * size.height;
      if (h > 0) {
        final barRect = RRect.fromRectAndRadius(
          Rect.fromLTWH(x, size.height - h, barW, h),
          const Radius.circular(4),
        );
        canvas.drawRRect(barRect, barPaint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _BarChartPainter old) =>
      old.values != values || old.barColor != barColor;
}
