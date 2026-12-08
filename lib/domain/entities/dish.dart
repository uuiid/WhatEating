class Ingredient {
  const Ingredient({
    required this.id,
    required this.name,
    required this.normalizedName,
    this.createdAt,
  });

  final String id;
  final String name;
  final String normalizedName;
  final DateTime? createdAt;

  @override
  bool operator ==(Object other) => other is Ingredient && other.id == id;

  @override
  int get hashCode => id.hashCode;

  @override
  String toString() => 'Ingredient($id, $name)';
}

class DishIngredient {
  const DishIngredient({
    required this.ingredient,
    this.amount = '',
  });

  final Ingredient ingredient;
  final String amount;

  DishIngredient copyWith({Ingredient? ingredient, String? amount}) =>
      DishIngredient(
        ingredient: ingredient ?? this.ingredient,
        amount: amount ?? this.amount,
      );

  @override
  bool operator ==(Object other) =>
      other is DishIngredient &&
      other.ingredient.id == ingredient.id &&
      other.amount == amount;

  @override
  int get hashCode => Object.hash(ingredient.id, amount);

  @override
  String toString() =>
      amount.isEmpty ? ingredient.name : '${ingredient.name} $amount';
}

class Dish {
  const Dish({
    required this.id,
    required this.name,
    required this.normalizedName,
    this.recipe = '',
    this.ingredients = const [],
    this.tags = const [],
    this.createdAt,
  });

  final String id;
  final String name;
  final String normalizedName;
  final String recipe;
  final List<DishIngredient> ingredients;
  final List<String> tags;
  final DateTime? createdAt;

  Dish copyWith({
    String? name,
    String? normalizedName,
    String? recipe,
    List<DishIngredient>? ingredients,
    List<String>? tags,
    DateTime? createdAt,
  }) {
    return Dish(
      id: id,
      name: name ?? this.name,
      normalizedName: normalizedName ?? this.normalizedName,
      recipe: recipe ?? this.recipe,
      ingredients: ingredients ?? this.ingredients,
      tags: tags ?? this.tags,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  @override
  bool operator ==(Object other) => other is Dish && other.id == id;

  @override
  int get hashCode => id.hashCode;

  @override
  String toString() => 'Dish($id, $name)';
}
