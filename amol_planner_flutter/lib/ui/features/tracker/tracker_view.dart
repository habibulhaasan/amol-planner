import 'package:flutter/material.dart';

import '../../../domain/constants.dart';
import '../../../domain/models.dart';
import '../../core/planner_vm.dart';

class TrackerView extends StatelessWidget {
  const TrackerView({super.key, required this.vm});

  final PlannerViewModel vm;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final y = vm.viewYear;
    final m0 = vm.viewMonth0;
    final nDays = daysInMonth(y, m0);
    final mState = vm.monthOf(y, m0);
    final cats = vm.catsOf(y, m0);

    return ListView(
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 88),
      children: [
        Row(
          children: [
            IconButton.outlined(
              onPressed: () => vm.shiftMonth(-1),
              icon: const Icon(Icons.chevron_left),
            ),
            Expanded(
              child: Center(
                child: Text(
                  '${mb[m0]} ${toBnDigits(y)}',
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
            IconButton.outlined(
              onPressed: () => vm.shiftMonth(1),
              icon: const Icon(Icons.chevron_right),
            ),
          ],
        ),
        const SizedBox(height: 10),
        for (final cat in cats)
          Builder(
            builder: (context) {
              final visible = cat.h
                  .where((h) => isHabitVisibleInMonth(h, y, m0))
                  .toList();
              if (visible.isEmpty) return const SizedBox.shrink();
              return Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Card(
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          cat.n,
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            color: cs.primary,
                          ),
                        ),
                        const SizedBox(height: 8),
                        for (final h in visible)
                          Builder(
                            builder: (context) {
                              final checked = mState.c[h.id] ?? const [];
                              var schedCount = 0;
                              var doneCount = 0;
                              for (var d = 1; d <= nDays; d++) {
                                if (isHabitScheduled(h, m0, d, y)) {
                                  schedCount++;
                                  if (checked.contains(d)) doneCount++;
                                }
                              }
                              return Padding(
                                padding: const EdgeInsets.only(bottom: 10),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        Expanded(
                                          child: Text(
                                            h.n,
                                            style: const TextStyle(
                                              fontSize: 14.5,
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                        ),
                                        Text(
                                          '${toBnDigits(doneCount)}/${toBnDigits(schedCount)}',
                                          style: TextStyle(
                                            fontSize: 12.5,
                                            color: cs.primary,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 6),
                                    SizedBox(
                                      height: 32,
                                      child: ListView.separated(
                                        scrollDirection: Axis.horizontal,
                                        itemCount: nDays,
                                        separatorBuilder: (_, _) =>
                                            const SizedBox(width: 4),
                                        itemBuilder: (context, idx) {
                                          final d = idx + 1;
                                          final ok =
                                              isHabitScheduled(h, m0, d, y);
                                          final on = checked.contains(d);
                                          if (!ok) {
                                            return Container(
                                              width: 28,
                                              alignment: Alignment.center,
                                              decoration: BoxDecoration(
                                                color: cs.surfaceContainerHighest
                                                    .withValues(alpha: 0.45),
                                                borderRadius:
                                                    BorderRadius.circular(8),
                                              ),
                                              child: Text(
                                                toBnDigits(d),
                                                style: TextStyle(
                                                  fontSize: 11,
                                                  color: cs.onSurfaceVariant
                                                      .withValues(alpha: 0.45),
                                                ),
                                              ),
                                            );
                                          }
                                          return InkWell(
                                            borderRadius:
                                                BorderRadius.circular(8),
                                            onTap: () => vm.toggleHabit(
                                              y,
                                              m0,
                                              h.id,
                                              d,
                                              !on,
                                            ),
                                            child: Container(
                                              width: 28,
                                              alignment: Alignment.center,
                                              decoration: BoxDecoration(
                                                color: on
                                                    ? cs.primary
                                                    : cs.surfaceContainerLow,
                                                borderRadius:
                                                    BorderRadius.circular(8),
                                                border: Border.all(
                                                  color: on
                                                      ? cs.primary
                                                      : cs.outlineVariant,
                                                ),
                                              ),
                                              child: Text(
                                                toBnDigits(d),
                                                style: TextStyle(
                                                  fontSize: 11.5,
                                                  fontWeight: FontWeight.w600,
                                                  color: on
                                                      ? cs.onPrimary
                                                      : cs.onSurface,
                                                ),
                                              ),
                                            ),
                                          );
                                        },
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
              );
            },
          ),
      ],
    );
  }
}
