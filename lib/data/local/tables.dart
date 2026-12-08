import 'package:drift/drift.dart';

class Dishes extends Table {
  TextColumn get id => text()();
  TextColumn get name => text()();
  TextColumn get normalizedName => text().unique()();
  TextColumn get recipe => text().withDefault(const Constant(''))();
  TextColumn get tags => text().withDefault(const Constant(''))();
  IntColumn get createdAt => integer().nullable()();

  @override
  Set<Column> get primaryKey => {id};
}

class Ingredients extends Table {
  TextColumn get id => text()();
  TextColumn get name => text()();
  TextColumn get normalizedName => text().unique()();
  IntColumn get createdAt => integer().nullable()();

  @override
  Set<Column> get primaryKey => {id};
}

class DishIngredients extends Table {
  TextColumn get dishId =>
      text().references(Dishes, #id, onDelete: KeyAction.cascade)();
  TextColumn get ingredientId =>
      text().references(Ingredients, #id, onDelete: KeyAction.cascade)();
  TextColumn get amount => text().withDefault(const Constant(''))();
  IntColumn get sortOrder => integer().withDefault(const Constant(0))();

  @override
  Set<Column> get primaryKey => {dishId, ingredientId};
}

class MealEntries extends Table {
  TextColumn get id => text()();
  IntColumn get date => integer()();
  IntColumn get mealType => integer()();
  TextColumn get dishId =>
      text().references(Dishes, #id, onDelete: KeyAction.cascade)();
  TextColumn get note => text().withDefault(const Constant(''))();

  @override
  Set<Column> get primaryKey => {id};
}
