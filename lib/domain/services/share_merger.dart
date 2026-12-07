import '../entities/dish.dart';
import '../entities/meal.dart';
import '../entities/share_payload.dart';

class ShareMerger {
  static ShareMergeResult merge({
    required SharePayload incoming,
    required List<Dish> localDishes,
    required Map<String, MealEntry> localEntriesBySlot,
    Set<String> excludedSlots = const {},
  }) {
    final localByName = {
      for (final dish in localDishes) dish.normalizedName: dish,
    };

    final mergedDishes = <String, Dish>{};
    for (final dish in localDishes) {
      mergedDishes[dish.id] = dish;
    }

    final incomingIdToLocalId = <String, String>{};
    for (final dish in incoming.dishes) {
      final local = localByName[dish.normalizedName];
      if (local == null) {
        mergedDishes[dish.id] = dish;
        incomingIdToLocalId[dish.id] = dish.id;
      } else {
        incomingIdToLocalId[dish.id] = local.id;
        final keptRecipe = local.recipe.isNotEmpty ? local.recipe : dish.recipe;
        mergedDishes[local.id] = local.copyWith(
          name: dish.name,
          recipe: keptRecipe,
          tags: dish.tags.isEmpty ? local.tags : dish.tags,
          createdAt: local.createdAt ?? dish.createdAt,
        );
      }
    }

    String nameOfDishId(String id) {
      for (final dish in localDishes) {
        if (dish.id == id) return dish.name;
      }
      for (final dish in incoming.dishes) {
        if (dish.id == id) return dish.name;
      }
      return id;
    }

    final conflicts = <MealSlotConflict>[];
    final mergedEntries = <MealEntry>[];
    for (final entry in incoming.entries) {
      final key = conflictKey(entry.date, entry.mealType);
      final local = localEntriesBySlot[key];
      if (local != null) {
        conflicts.add(
          MealSlotConflict(
            date: entry.date,
            mealType: entry.mealType,
            localDishName: nameOfDishId(local.dishId),
            incomingDishName: nameOfDishId(entry.dishId),
          ),
        );
        if (excludedSlots.contains(key)) continue;
      }
      mergedEntries.add(
        entry.copyWith(dishId: incomingIdToLocalId[entry.dishId] ?? entry.dishId),
      );
    }

    return ShareMergeResult(
      dishes: mergedDishes.values.toList(),
      entries: mergedEntries,
      conflicts: conflicts,
    );
  }
}
