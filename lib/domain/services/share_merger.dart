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

    final incomingIdToLocalId = <String, String>{};
    final dishesToWrite = <String, Dish>{};

    for (final dish in incoming.dishes) {
      final local = localByName[dish.normalizedName];
      if (local == null) {
        dishesToWrite[dish.id] = dish;
        incomingIdToLocalId[dish.id] = dish.id;
      } else {
        incomingIdToLocalId[dish.id] = local.id;
        final keptRecipe = local.recipe.isNotEmpty ? local.recipe : dish.recipe;
        final keptIngredients = local.ingredients.isNotEmpty
            ? local.ingredients
            : dish.ingredients;
        final merged = local.copyWith(
          name: dish.name,
          recipe: keptRecipe,
          ingredients: keptIngredients,
          tags: dish.tags.isEmpty ? local.tags : dish.tags,
          createdAt: local.createdAt ?? dish.createdAt,
        );
        if (merged.recipe != local.recipe ||
            !_sameIngredients(merged.ingredients, local.ingredients) ||
            !_sameTags(merged.tags, local.tags)) {
          dishesToWrite[local.id] = merged;
        }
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
      dishes: dishesToWrite.values.toList(),
      entries: mergedEntries,
      conflicts: conflicts,
    );
  }

  static bool _sameIngredients(
    List<DishIngredient> a,
    List<DishIngredient> b,
  ) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }

  static bool _sameTags(List<String> a, List<String> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }
}
