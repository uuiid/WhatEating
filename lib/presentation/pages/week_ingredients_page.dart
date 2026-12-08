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

          final occurrences = <String, int>{};
          for (final plan in plans) {
            for (final entry in plan.entries) {
              occurrences[entry.dishId] = (occurrences[entry.dishId] ?? 0) + 1;
            }
          }

          if (occurrences.isEmpty) {
            return Center(
              child: Text(
                '本周还没有安排菜谱',
                style: TextStyle(color: theme.colorScheme.outline),
              ),
            );
          }

          final usage = <String, List<String>>{};
          final names = <String, String>{};
          final usedDishes = <String>{};
          for (final dishId in occurrences.keys) {
            final dish = byId[dishId];
            if (dish == null) continue;
            usedDishes.add(dish.name);
            for (final item in dish.ingredients) {
              final key = item.ingredient.id;
              names[key] = item.ingredient.name;
              final label = item.amount.isEmpty
                  ? dish.name
                  : '${dish.name}（${item.amount}）';
              usage.putIfAbsent(key, () => []).add(label);
            }
          }

          final keys = usage.keys.toList()
            ..sort((a, b) => (names[a] ?? '').compareTo(names[b] ?? ''));

          if (keys.isEmpty) {
            return Center(
              child: Text(
                '本周的菜谱还没有填写材料',
                style: TextStyle(color: theme.colorScheme.outline),
              ),
            );
          }

          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Text(
                '共 ${usedDishes.length} 道菜，${keys.length} 种材料',
                style: theme.textTheme.titleSmall,
              ),
              const SizedBox(height: 12),
              Text('材料清单', style: theme.textTheme.titleMedium),
              const SizedBox(height: 8),
              Card(
                margin: EdgeInsets.zero,
                child: Column(
                  children: [
                    for (var i = 0; i < keys.length; i++) ...[
                      if (i > 0) const Divider(height: 1),
                      CheckboxListTile(
                        value: false,
                        onChanged: (_) {},
                        dense: true,
                        controlAffinity: ListTileControlAffinity.leading,
                        title: Text(names[keys[i]] ?? keys[i]),
                        subtitle: Text(
                          usage[keys[i]]!.join('、'),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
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
