import 'package:drift/drift.dart';

import '../../core/utils/text_similarity.dart';
import '../../domain/entities/dish.dart';
import '../../domain/repositories/dish_repository.dart';
import '../local/app_database.dart' as db;

class DriftDishRepository implements DishRepository {
  DriftDishRepository(this._db);

  final db.AppDatabase _db;

  Ingredient _ingredientToEntity(db.Ingredient row) => Ingredient(
    id: row.id,
    name: row.name,
    normalizedName: row.normalizedName,
    createdAt: row.createdAt == null
        ? null
        : DateTime.fromMillisecondsSinceEpoch(row.createdAt!),
  );

  Future<Map<String, List<DishIngredient>>> _ingredientsForDishes(
    List<String> dishIds,
  ) async {
    if (dishIds.isEmpty) return {};
    final rows =
        await (_db.select(_db.dishIngredients)
              ..where((t) => t.dishId.isIn(dishIds))
              ..orderBy([(t) => OrderingTerm(expression: t.sortOrder)]))
            .get();
    if (rows.isEmpty) return {};

    final ingredientIds = rows.map((r) => r.ingredientId).toSet().toList();
    final ingredientRows =
        await (_db.select(_db.ingredients)
              ..where((t) => t.id.isIn(ingredientIds)))
            .get();
    final byId = {for (final row in ingredientRows) row.id: _ingredientToEntity(row)};

    final result = <String, List<DishIngredient>>{};
    for (final row in rows) {
      final ingredient = byId[row.ingredientId];
      if (ingredient == null) continue;
      result
          .putIfAbsent(row.dishId, () => [])
          .add(DishIngredient(ingredient: ingredient, amount: row.amount));
    }
    return result;
  }

  Future<Dish> _toEntity(db.Dishe row) async {
    final ingredientsMap = await _ingredientsForDishes([row.id]);
    return Dish(
      id: row.id,
      name: row.name,
      normalizedName: row.normalizedName,
      recipe: row.recipe,
      ingredients: ingredientsMap[row.id] ?? const <DishIngredient>[],
      tags: row.tags.isEmpty ? const <String>[] : row.tags.split('\u0001'),
      createdAt: row.createdAt == null
          ? null
          : DateTime.fromMillisecondsSinceEpoch(row.createdAt!),
    );
  }

  Future<Dish?> _findByNormalizedName(String normalizedName) async {
    final row =
        await (_db.select(_db.dishes)
              ..where((t) => t.normalizedName.equals(normalizedName))
              ..limit(1))
            .getSingleOrNull();
    return row == null ? null : _toEntity(row);
  }

  @override
  Future<List<Dish>> getAll() async {
    final rows = await _db.select(_db.dishes).get();
    if (rows.isEmpty) return const <Dish>[];
    final ingredientsMap = await _ingredientsForDishes(
      rows.map((r) => r.id).toList(),
    );
    return [
      for (final row in rows)
        Dish(
          id: row.id,
          name: row.name,
          normalizedName: row.normalizedName,
          recipe: row.recipe,
          ingredients:
              ingredientsMap[row.id] ?? const <DishIngredient>[],
          tags: row.tags.isEmpty ? const <String>[] : row.tags.split('\u0001'),
          createdAt: row.createdAt == null
              ? null
              : DateTime.fromMillisecondsSinceEpoch(row.createdAt!),
        ),
    ];
  }

  @override
  Future<Dish?> getById(String id) async {
    final row =
        await (_db.select(_db.dishes)
              ..where((t) => t.id.equals(id))
              ..limit(1))
            .getSingleOrNull();
    return row == null ? null : _toEntity(row);
  }

  @override
  Future<Dish?> findByNormalizedName(String normalizedName) =>
      _findByNormalizedName(normalizedName);

  Future<Ingredient> ensureIngredient(String name) async {
    final normalized = normalizeDishName(name);
    final existing =
        await (_db.select(_db.ingredients)
              ..where((t) => t.normalizedName.equals(normalized))
              ..limit(1))
            .getSingleOrNull();
    if (existing != null) return _ingredientToEntity(existing);
    await _db.into(_db.ingredients).insert(
      db.IngredientsCompanion.insert(
        id: normalized,
        name: name.trim(),
        normalizedName: normalized,
        createdAt: Value(DateTime.now().millisecondsSinceEpoch),
      ),
    );
    return Ingredient(
      id: normalized,
      name: name.trim(),
      normalizedName: normalized,
      createdAt: DateTime.now(),
    );
  }

  @override
  Future<List<Ingredient>> getAllIngredients() async {
    final rows = await _db.select(_db.ingredients).get();
    return rows.map(_ingredientToEntity).toList();
  }

  @override
  Future<List<Ingredient>> searchIngredients(
    String query, {
    int limit = 8,
  }) async {
    final normalized = normalizeDishName(query);
    if (normalized.isEmpty) return const <Ingredient>[];
    final all = await getAllIngredients();
    final scored = <({Ingredient ingredient, double score})>[];
    for (final item in all) {
      final score = dishNameSimilarity(normalized, item.normalizedName);
      if (score >= 0.3) scored.add((ingredient: item, score: score));
    }
    scored.sort((a, b) => b.score.compareTo(a.score));
    return scored.take(limit).map((e) => e.ingredient).toList();
  }

  @override
  Future<Dish> save(Dish dish) async {
    final existing = await _findByNormalizedName(dish.normalizedName);
    final targetId = existing?.id ?? dish.id;
    final merged = existing == null
        ? dish
        : existing.copyWith(
            name: dish.name,
            recipe: dish.recipe.isEmpty ? existing.recipe : dish.recipe,
            ingredients: dish.ingredients.isEmpty
                ? existing.ingredients
                : dish.ingredients,
            tags: dish.tags,
            createdAt: dish.createdAt,
          );

    await _db.transaction(() async {
      await _db
          .into(_db.dishes)
          .insertOnConflictUpdate(
            db.DishesCompanion.insert(
              id: targetId,
              name: merged.name,
              normalizedName: merged.normalizedName,
              recipe: Value(merged.recipe),
              tags: Value(merged.tags.join('\u0001')),
              createdAt: Value(merged.createdAt?.millisecondsSinceEpoch),
            ),
          );

      if (existing != null && existing.id != dish.id) {
        await (_db.update(_db.mealEntries)
              ..where((t) => t.dishId.equals(dish.id)))
            .write(db.MealEntriesCompanion(dishId: Value(existing.id)));
      }

      if (dish.ingredients.isNotEmpty) {
        await (_db.delete(_db.dishIngredients)
              ..where((t) => t.dishId.equals(targetId)))
            .go();
        for (var i = 0; i < merged.ingredients.length; i++) {
          final item = merged.ingredients[i];
          await _db.into(_db.dishIngredients).insertOnConflictUpdate(
            db.DishIngredientsCompanion.insert(
              dishId: targetId,
              ingredientId: item.ingredient.id,
              amount: Value(item.amount),
              sortOrder: Value(i),
            ),
          );
        }
      }
    });

    return Dish(
      id: targetId,
      name: merged.name,
      normalizedName: merged.normalizedName,
      recipe: merged.recipe,
      ingredients: merged.ingredients,
      tags: merged.tags,
      createdAt: merged.createdAt,
    );
  }

  @override
  Future<List<Dish>> searchSimilar(String query, {int limit = 8}) async {
    final normalized = normalizeDishName(query);
    if (normalized.isEmpty) return const <Dish>[];
    final all = await getAll();
    return searchSimilarDishes(
      normalized,
      all,
      limit: limit,
    ).map((scored) => scored.dish).toList();
  }
}
