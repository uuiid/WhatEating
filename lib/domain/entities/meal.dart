/// 餐次类型：早、中、晚三餐 + 上午茶、下午茶。
enum MealType {
  breakfast('早餐', 0),
  lunch('午餐', 1),
  dinner('晚餐', 2),
  morningTea('上午茶', 3),
  afternoonTea('下午茶', 4);

  const MealType(this.label, this.order);

  /// 展示名称。
  final String label;

  /// 在一天中的先后顺序，用于排序。
  final int order;
}

/// 某一天中某个餐次槽位的安排，指向一个 Dish（通过 dishId）。
class MealEntry {
  const MealEntry({
    required this.id,
    required this.date,
    required this.mealType,
    required this.dishId,
    this.note = '',
  });

  final String id;

  /// 该餐次所属日期（仅年月日有意义）。
  final DateTime date;

  final MealType mealType;

  /// 引用的菜品 ID（对应 Dish.id）。
  final String dishId;

  /// 可选备注，例如 "少油"。
  final String note;

  MealEntry copyWith({
    DateTime? date,
    MealType? mealType,
    String? dishId,
    String? note,
  }) {
    return MealEntry(
      id: id,
      date: date ?? this.date,
      mealType: mealType ?? this.mealType,
      dishId: dishId ?? this.dishId,
      note: note ?? this.note,
    );
  }

  @override
  bool operator ==(Object other) => other is MealEntry && other.id == id;

  @override
  int get hashCode => id.hashCode;
}

/// 某一天的三餐 + 茶点计划。
class DailyMealPlan {
  const DailyMealPlan({required this.date, required this.entries});

  final DateTime date;
  final List<MealEntry> entries;

  /// 按餐次取条目，未安排时返回 null。
  MealEntry? entryFor(MealType type) {
    for (final e in entries) {
      if (e.mealType == type) return e;
    }
    return null;
  }
}
