import 'package:drift/drift.dart';

import '../../core/utils/text_similarity.dart';
import '../../domain/entities/dish.dart';
import '../../domain/repositories/dish_repository.dart';
import '../local/app_database.dart';

class DriftDishRepository implements DishRepository {
  DriftDishRepository(this._db);

  final AppDatabase _db;

  Dish _toEntity(Dishe row) => Dish(
    id: row.id,
    name: row.name,
    normalizedName: row.normalizedName,
    recipe: row.recipe,
    ingredients: row.ingredients,
    tags: row.tags.isEmpty ? const <String>[] : row.tags.split('\u0001'),
    createdAt: row.createdAt == null
        ? null
        : DateTime.fromMillisecondsSinceEpoch(row.createdAt!),
  );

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
    return rows.map(_toEntity).toList();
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

    await _db
        .into(_db.dishes)
        .insertOnConflictUpdate(
          DishesCompanion.insert(
            id: targetId,
            name: merged.name,
            normalizedName: merged.normalizedName,
            recipe: Value(merged.recipe),
            ingredients: Value(merged.ingredients),
            tags: Value(merged.tags.join('\u0001')),
            createdAt: Value(merged.createdAt?.millisecondsSinceEpoch),
          ),
        );

    if (existing != null && existing.id != dish.id) {
      await (_db.update(_db.mealEntries)
            ..where((t) => t.dishId.equals(dish.id)))
          .write(MealEntriesCompanion(dishId: Value(existing.id)));
    }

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
