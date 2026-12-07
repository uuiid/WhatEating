import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/entities/dish.dart';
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
              return ListView.builder(
                padding: const EdgeInsets.all(8),
                itemCount: days.length,
                itemBuilder: (context, index) {
                  final day = days[index];
                  final plan = byDay[day];
                  final isSelected =
                      day.year == selected.year &&
                      day.month == selected.month &&
                      day.day == selected.day;
                  return _DayRow(
                    date: day,
                    weekdayLabel: _weekdayLabels[index],
                    meals: [
                      for (final entry in plan?.entries ?? const <MealEntry>[])
                        MapEntry(
                          entry.mealType,
                          dishNames[entry.dishId] ?? entry.dishId,
                        ),
                    ],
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
    return day.year == now.year && day.month == now.month && day.day == now.day;
  }
}

class _DayRow extends StatelessWidget {
  const _DayRow({
    required this.date,
    required this.weekdayLabel,
    required this.meals,
    required this.isSelected,
    required this.isToday,
    required this.onTap,
  });

  final DateTime date;
  final String weekdayLabel;
  final List<MapEntry<MealType, String>> meals;
  final bool isSelected;
  final bool isToday;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    final Color background;
    if (isSelected) {
      background = scheme.primaryContainer;
    } else if (meals.isNotEmpty) {
      background = scheme.surfaceContainerHighest;
    } else {
      background = scheme.surface;
    }

    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: InkWell(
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
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: 56,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '周$weekdayLabel',
                      style: theme.textTheme.labelMedium?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${date.month}/${date.day}',
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                        color: isSelected ? scheme.onPrimaryContainer : null,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: meals.isEmpty
                    ? Padding(
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        child: Text(
                          '未安排',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: scheme.outline,
                          ),
                        ),
                      )
                    : Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          for (final meal in meals)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 4),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    meal.key.label,
                                    style: theme.textTheme.labelSmall?.copyWith(
                                      color: scheme.onSurfaceVariant,
                                    ),
                                  ),
                                  Text(
                                    meal.value,
                                    style: theme.textTheme.bodyMedium,
                                  ),
                                ],
                              ),
                            ),
                        ],
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
