import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/entities/meal.dart';
import '../controllers/providers.dart';
import '../controllers/selected_date.dart';
import '../controllers/week_start.dart';

const _weekdayLabels = ['一', '二', '三', '四', '五', '六', '日'];

class WeekView extends ConsumerWidget {
  const WeekView({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final days = ref.watch(weekDaysProvider);
    final plansAsync = ref.watch(weekPlansProvider);
    final selected = ref.watch(selectedDateProvider);
    final theme = Theme.of(context);

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          child: Row(
            children: [
              IconButton(
                icon: const Icon(Icons.chevron_left),
                tooltip: '上一周',
                onPressed: () =>
                    ref.read(weekStartProvider.notifier).shift(-1),
              ),
              Expanded(
                child: Text(
                  '${days.first.year}年${days.first.month}月${days.first.day}日'
                  ' - '
                  '${days.last.month}月${days.last.day}日',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.titleSmall,
                ),
              ),
              IconButton(
                icon: const Icon(Icons.chevron_right),
                tooltip: '下一周',
                onPressed: () => ref.read(weekStartProvider.notifier).shift(1),
              ),
            ],
          ),
        ),
        Expanded(
          child: plansAsync.when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (error, _) => Center(child: Text('加载失败：$error')),
            data: (plans) {
              final byDay = {
                for (final plan in plans)
                  DateTime(plan.date.year, plan.date.month, plan.date.day):
                      plan,
              };
              return GridView.builder(
                padding: const EdgeInsets.all(8),
                gridDelegate:
                    const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 7,
                      crossAxisSpacing: 6,
                      mainAxisSpacing: 6,
                      childAspectRatio: 0.62,
                    ),
                itemCount: days.length,
                itemBuilder: (context, index) {
                  final day = days[index];
                  final plan = byDay[day];
                  final isSelected =
                      day.year == selected.year &&
                      day.month == selected.month &&
                      day.day == selected.day;
                  return _DayCell(
                    date: day,
                    weekdayLabel: _weekdayLabels[index],
                    filledSlots: plan?.entries.length ?? 0,
                    isSelected: isSelected,
                    isToday: _isToday(day),
                    onTap: () {
                      ref.read(selectedDateProvider.notifier).set(day);
                      final controller = DefaultTabController.maybeOf(context);
                      if (controller != null && controller.index != 0) {
                        controller.animateTo(0);
                      }
                    },
                  );
                },
              );
            },
          ),
        ),
      ],
    );
  }

  static bool _isToday(DateTime day) {
    final now = DateTime.now();
    return day.year == now.year &&
        day.month == now.month &&
        day.day == now.day;
  }
}

class _DayCell extends StatelessWidget {
  const _DayCell({
    required this.date,
    required this.weekdayLabel,
    required this.filledSlots,
    required this.isSelected,
    required this.isToday,
    required this.onTap,
  });

  final DateTime date;
  final String weekdayLabel;
  final int filledSlots;
  final bool isSelected;
  final bool isToday;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final total = MealType.values.length;

    final Color background;
    if (isSelected) {
      background = scheme.primaryContainer;
    } else if (filledSlots > 0) {
      background = scheme.surfaceContainerHighest;
    } else {
      background = scheme.surface;
    }

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Ink(
        decoration: BoxDecoration(
          color: background,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: isToday ? scheme.primary : scheme.outlineVariant,
            width: isToday ? 2 : 1,
          ),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              weekdayLabel,
              style: theme.textTheme.labelSmall?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              '${date.day}',
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.bold,
                color: isSelected ? scheme.onPrimaryContainer : null,
              ),
            ),
            const SizedBox(height: 6),
            if (filledSlots > 0)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: scheme.primary,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  '$filledSlots/$total',
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: scheme.onPrimary,
                  ),
                ),
              )
            else
              Text(
                '—',
                style: theme.textTheme.labelSmall?.copyWith(
                  color: scheme.outline,
                ),
              ),
          ],
        ),
      ),
    );
  }
}
