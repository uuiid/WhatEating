import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/entities/dish.dart';
import '../../domain/entities/meal.dart';
import '../../domain/repositories/dish_repository.dart';
import '../../domain/repositories/meal_plan_repository.dart';
import '../controllers/providers.dart';
import '../controllers/selected_date.dart';
import 'dish_picker_page.dart';

class HomePage extends ConsumerWidget {
  const HomePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final planAsync = ref.watch(todayPlanProvider);
    final types = MealType.values.toList()
      ..sort((a, b) => a.order.compareTo(b.order));

    return Scaffold(
      appBar: AppBar(title: const Text('今天吃什么')),
      body: planAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, _) => Center(child: Text('加载失败：$error')),
        data: (plan) => ListView(
          children: [
            for (final type in types)
              _MealSlotTile(
                type: type,
                entry: plan.entryFor(type),
                allDishes:
                    ref.watch(allDishesProvider).valueOrNull ?? const <Dish>[],
              ),
          ],
        ),
      ),
    );
  }
}

class _MealSlotTile extends ConsumerWidget {
  const _MealSlotTile({
    required this.type,
    required this.entry,
    required this.allDishes,
  });

  final MealType type;
  final MealEntry? entry;
  final List<Dish> allDishes;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final entry = this.entry;
    final dish = entry == null
        ? null
        : allDishes.where((d) => d.id == entry.dishId).firstOrNull;

    return ListTile(
      leading: CircleAvatar(child: Text('${type.order + 1}')),
      title: Text(type.label, style: theme.textTheme.titleMedium),
      subtitle: Text(dish?.name ?? '点击添加菜品'),
      trailing: const Icon(Icons.add_circle_outline),
      onLongPress: entry == null
          ? null
          : () async {
              await ref.read(mealPlanRepositoryProvider).removeEntry(entry.id);
              ref.invalidate(todayPlanProvider);
            },
      onTap: () async {
        final planRepo = ref.read(mealPlanRepositoryProvider);
        final date = ref.read(selectedDateProvider);
        final picked = await Navigator.of(
          context,
        ).push<Dish>(MaterialPageRoute(builder: (_) => const DishPickerPage()));
        if (picked == null) return;
        final me =
            entry ??
            MealEntry(
              id: '${date.millisecondsSinceEpoch}_${type.order}',
              date: date,
              mealType: type,
              dishId: picked.id,
            );
        await planRepo.upsertEntry(me.copyWith(dishId: picked.id));
        ref.invalidate(todayPlanProvider);
        ref.invalidate(allDishesProvider);
      },
    );
  }
}
