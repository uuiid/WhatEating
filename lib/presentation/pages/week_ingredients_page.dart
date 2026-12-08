import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/entities/dish.dart';
import '../../domain/entities/meal.dart';
import '../controllers/providers.dart';
import '../controllers/week_start.dart';

class WeekIngredientsPage extends ConsumerWidget {
  const WeekIngredientsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final days = ref.watch(weekDaysProvider);
    final plansAsync = ref.watch(weekPlansProvider);
    final dishesAsync = ref.watch(allDishesProvider);
    final theme = Theme.of(context);

    final title =
        '${days.first.month}月${days.first.day}日 - '
        '${days.last.month}月${days.last.day}日';

    return Scaffold(
      appBar: AppBar(title: Text('本周材料 · $title')),
      body: plansAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, _) => Center(child: Text('加载失败：$error')),
        data: (plans) {
          final dishes = dishesAsync.value ?? const <Dish>[];
          final byId = {for (final dish in dishes) dish.id: dish};

          final usedDishIds = <String>{};
          final occurrences = <String, List<MealEntry>>{};
          for (final plan in plans) {
            for (final entry in plan.entries) {
              usedDishIds.add(entry.dishId);
              occurrences.putIfAbsent(entry.dishId, () => []).add(entry);
            }
          }

          if (usedDishIds.isEmpty) {
            return Center(
              child: Text(
                '本周还没有安排菜谱',
                style: TextStyle(color: theme.colorScheme.outline),
              ),
            );
          }

          final items = <String, Set<String>>{};
          final dishLines = <String, List<String>>{};
          for (final id in usedDishIds) {
            final dish = byId[id];
            if (dish == null) continue;
            final lines = [
              for (final line in dish.ingredients.split('\n'))
                if (line.trim().isNotEmpty) line.trim(),
            ];
            if (lines.isEmpty) {
              dishLines[id] = ['（未填写材料）'];
              continue;
            }
            dishLines[id] = lines;
            for (final line in lines) {
              items.putIfAbsent(line, () => <String>{}).add(dish.name);
            }
          }

          final sortedItems = items.keys.toList()..sort();
          final sortedDishes = dishLines.keys.toList()..sort();

          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Text(
                '共 ${sortedDishes.length} 道菜，${sortedItems.length} 种材料',
                style: theme.textTheme.titleSmall,
              ),
              const SizedBox(height: 12),
              if (sortedItems.isNotEmpty) ...[
                Text('材料清单', style: theme.textTheme.titleMedium),
                const SizedBox(height: 8),
                Card(
                  margin: EdgeInsets.zero,
                  child: Column(
                    children: [
                      for (var i = 0; i < sortedItems.length; i++) ...[
                        if (i > 0) const Divider(height: 1),
                        CheckboxListTile(
                          value: false,
                          onChanged: (_) {},
                          dense: true,
                          controlAffinity: ListTileControlAffinity.leading,
                          title: Text(sortedItems[i]),
                          subtitle: Text(
                            (items[sortedItems[i]]!.toList()..sort())
                                .join('、'),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 20),
              ],
              Text('按菜品', style: theme.textTheme.titleMedium),
              const SizedBox(height: 8),
              for (final id in sortedDishes)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              byId[id]?.name ?? id,
                              style: theme.textTheme.titleSmall,
                            ),
                          ),
                          Text(
                            '${occurrences[id]?.length ?? 0} 次',
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: theme.colorScheme.outline,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      for (final line in dishLines[id]!)
                        Padding(
                          padding: const EdgeInsets.only(left: 8, top: 2),
                          child: Text('· $line', style: theme.textTheme.bodySmall),
                        ),
                    ],
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}
