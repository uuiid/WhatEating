import '../entities/dish.dart';
import '../entities/meal.dart';

enum ShareRange {
  week('week'),
  month('month'),
  custom('custom');

  const ShareRange(this.code);

  final String code;

  static ShareRange fromCode(String code) =>
      ShareRange.values.firstWhere((r) => r.code == code);
}

class SharePayload {
  const SharePayload({
    required this.version,
    required this.range,
    required this.start,
    required this.end,
    required this.dishes,
    required this.entries,
  });

  static const int currentVersion = 1;

  final int version;
  final ShareRange range;
  final DateTime start;
  final DateTime end;
  final List<Dish> dishes;
  final List<MealEntry> entries;

  Map<String, Object?> toJson() => {
    'version': version,
    'range': range.code,
    'start': _dateToJson(start),
    'end': _dateToJson(end),
    'dishes': [
      for (final dish in dishes)
        {
          'id': dish.id,
          'name': dish.name,
          'normalizedName': dish.normalizedName,
          'recipe': dish.recipe,
          'ingredients': [
            for (final item in dish.ingredients)
              {
                'name': item.ingredient.name,
                'normalizedName': item.ingredient.normalizedName,
                'amount': item.amount,
              },
          ],
          'tags': dish.tags,
          'createdAt': dish.createdAt?.toIso8601String(),
        },
    ],
    'entries': [
      for (final entry in entries)
        {
          'id': entry.id,
          'date': _dateToJson(entry.date),
          'mealType': entry.mealType.name,
          'dishId': entry.dishId,
          'note': entry.note,
        },
    ],
  };

  factory SharePayload.fromJson(Map<String, Object?> json) {
    final version = json['version'];
    if (version is! int) {
      throw const FormatException('载荷缺少合法的 version');
    }
    if (version > currentVersion) {
      throw FormatException(
        '载荷版本 $version 高于当前支持版本 $currentVersion，请升级应用',
      );
    }

    final rawDishes = json['dishes'];
    final rawEntries = json['entries'];
    if (rawDishes is! List || rawEntries is! List) {
      throw const FormatException('载荷缺少 dishes 或 entries');
    }

    return SharePayload(
      version: version,
      range: ShareRange.fromCode(json['range'] as String),
      start: _dateFromJson(json['start'] as String),
      end: _dateFromJson(json['end'] as String),
      dishes: [
        for (final raw in rawDishes)
          _dishFromJson(raw as Map<String, Object?>),
      ],
      entries: [
        for (final raw in rawEntries)
          _entryFromJson(raw as Map<String, Object?>),
      ],
    );
  }
}

String _dateToJson(DateTime date) =>
    '${date.year.toString().padLeft(4, '0')}-'
    '${date.month.toString().padLeft(2, '0')}-'
    '${date.day.toString().padLeft(2, '0')}';

DateTime _dateFromJson(String value) {
  final parts = value.split('-');
  if (parts.length != 3) {
    throw FormatException('日期格式不正确：$value');
  }
  return DateTime(
    int.parse(parts[0]),
    int.parse(parts[1]),
    int.parse(parts[2]),
  );
}

Dish _dishFromJson(Map<String, Object?> json) {
  final tags = json['tags'];
  final createdAt = json['createdAt'];
  return Dish(
    id: json['id'] as String,
    name: json['name'] as String,
    normalizedName: json['normalizedName'] as String,
    recipe: (json['recipe'] as String?) ?? '',
    ingredients: _ingredientsFromJson(json['ingredients']),
    tags: tags is List ? tags.cast<String>() : const <String>[],
    createdAt: createdAt is String ? DateTime.parse(createdAt) : null,
  );
}

MealEntry _entryFromJson(Map<String, Object?> json) => MealEntry(
  id: json['id'] as String,
  date: _dateFromJson(json['date'] as String),
  mealType: MealType.values.firstWhere((t) => t.name == json['mealType']),
  dishId: json['dishId'] as String,
  note: (json['note'] as String?) ?? '',
);

class MealSlotConflict {
  const MealSlotConflict({
    required this.date,
    required this.mealType,
    required this.localDishName,
    required this.incomingDishName,
  });

  final DateTime date;
  final MealType mealType;
  final String localDishName;
  final String incomingDishName;

  String get key => conflictKey(date, mealType);
}

String conflictKey(DateTime date, MealType type) =>
    '${date.year}-${date.month}-${date.day}#${type.name}';

class ShareMergeResult {
  const ShareMergeResult({
    required this.dishes,
    required this.entries,
    required this.conflicts,
  });

  final List<Dish> dishes;
  final List<MealEntry> entries;
  final List<MealSlotConflict> conflicts;
}

List<DishIngredient> _ingredientsFromJson(Object? raw) {
  if (raw is! List) return const <DishIngredient>[];
  return [
    for (final item in raw.cast<Map<String, Object?>>())
      DishIngredient(
        ingredient: Ingredient(
          id: item['normalizedName'] as String,
          name: item['name'] as String,
          normalizedName: item['normalizedName'] as String,
        ),
        amount: (item['amount'] as String?) ?? '',
      ),
  ];
}
