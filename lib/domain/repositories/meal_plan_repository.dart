import '../entities/meal.dart';

/// 三餐计划仓库接口：管理按日期组织的餐次安排。
abstract interface class MealPlanRepository {
  /// 获取某一天的完整计划。
  Future<DailyMealPlan> getPlan(DateTime date);

  /// 新增或更新某一天的某个餐次。
  Future<void> upsertEntry(MealEntry entry);

  /// 删除某个餐次。
  Future<void> removeEntry(String entryId);

  /// 将某个餐次移动到另一天或另一个餐次（用于日历拖拽）。
  Future<void> moveEntry(String entryId, DateTime newDate, MealType newType);
}
