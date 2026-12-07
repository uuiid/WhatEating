import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/entities/dish.dart';
import '../../domain/entities/meal.dart';
import '../controllers/providers.dart';
import '../controllers/selected_date.dart';
import '../controllers/week_start.dart';

const _weekdayLabels = ['一', '二', '三', '四', '五', '六', '日'];

const _mainColumns = [MealType.lunch, MealType.dinner, MealType.afternoonTea];
const _foldedColumns = [MealType.breakfast, MealType.morningTea];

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
                onPressed: () => ref.read(weekStartProvider.notifier).shift(-1),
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
              final dishNames = {
                for (final dish
                    in ref.watch(allDishesProvider).value ?? const <Dish>[])
                  dish.id: dish.name,
              };

              String? dishFor(DailyMealPlan? plan, MealType type) {
                final entry = plan?.entryFor(type);
                if (entry == null) return null;
                return dishNames[entry.dishId] ?? entry.dishId;
              }

              final rows = <TableRow>[
                TableRow(
                  decoration: BoxDecoration(
                    color: theme.colorScheme.surfaceContainerHighest,
                  ),
                  children: [
                    const _HeaderCell('日期'),
                    for (final type in _mainColumns) _HeaderCell(type.label),
                  ],
                ),
                for (var i = 0; i < days.length; i++)
                  _dayRow(
                    context: context,
                    ref: ref,
                    day: days[i],
                    weekdayLabel: _weekdayLabels[i],
                    plan: byDay[days[i]],
                    dishFor: dishFor,
                    isSelected: _sameDay(days[i], selected),
                    isToday: _isToday(days[i]),
                  ),
              ];

              return SingleChildScrollView(
                padding: const EdgeInsets.all(8),
                child: Table(
                  border: TableBorder.all(
                    color: theme.colorScheme.outlineVariant,
                  ),
                  columnWidths: const {
                    0: FixedColumnWidth(72),
                    1: FlexColumnWidth(),
                    2: FlexColumnWidth(),
                    3: FlexColumnWidth(),
                  },
                  defaultVerticalAlignment: TableCellVerticalAlignment.middle,
                  children: rows,
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  static TableRow _dayRow({
    required BuildContext context,
    required WidgetRef ref,
    required DateTime day,
    required String weekdayLabel,
    required DailyMealPlan? plan,
    required String? Function(DailyMealPlan?, MealType) dishFor,
    required bool isSelected,
    required bool isToday,
  }) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    final folded = <String>[
      for (final type in _foldedColumns)
        if (dishFor(plan, type) case final dish?) '${type.label} $dish',
    ];

    return TableRow(
      decoration: BoxDecoration(
        color: isSelected ? scheme.primaryContainer : null,
      ),
      children: [
        InkWell(
          onTap: () {
            ref.read(selectedDateProvider.notifier).set(day);
            final controller = DefaultTabController.maybeOf(context);
            if (controller != null && controller.index != 0) {
              controller.animateTo(0);
            }
          },
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '周$weekdayLabel',
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
                Text(
                  '${day.month}/${day.day}',
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.bold,
                    color: isSelected ? scheme.onPrimaryContainer : null,
                  ),
                ),
                if (folded.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Text(
                      folded.join('\n'),
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: scheme.outline,
                        height: 1.2,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
        for (final type in _mainColumns)
          _DishCell(
            dish: dishFor(plan, type),
            isSelected: isSelected,
            isToday: isToday,
          ),
      ],
    );
  }

  static bool _sameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  static bool _isToday(DateTime day) => _sameDay(day, DateTime.now());
}

class _HeaderCell extends StatelessWidget {
  const _HeaderCell(this.label);

  final String label;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Text(
        label,
        textAlign: TextAlign.center,
        style: theme.textTheme.labelMedium?.copyWith(
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }
}

class _DishCell extends StatelessWidget {
  const _DishCell({
    required this.dish,
    required this.isSelected,
    required this.isToday,
  });

  final String? dish;
  final bool isSelected;
  final bool isToday;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final text = dish;

    if (text == null) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Text(
          '—',
          textAlign: TextAlign.center,
          style: theme.textTheme.labelSmall?.copyWith(color: scheme.outline),
        ),
      );
    }

    return Container(
      margin: const EdgeInsets.all(2),
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
      decoration: BoxDecoration(
        color: isSelected
            ? scheme.primary.withValues(alpha: 0.15)
            : isToday
            ? scheme.secondaryContainer.withValues(alpha: 0.5)
            : scheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        text,
        textAlign: TextAlign.center,
        overflow: TextOverflow.ellipsis,
        maxLines: 2,
        style: theme.textTheme.bodySmall,
      ),
    );
  }
}
