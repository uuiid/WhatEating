import '../../domain/entities/dish.dart';
import '../../domain/entities/meal.dart';
import '../../domain/entities/share_payload.dart';
import '../../domain/repositories/dish_repository.dart';
import '../../domain/repositories/meal_plan_repository.dart';
import '../../domain/services/share_merger.dart';
import '../../domain/services/share_service.dart';

class ShareRangeDates {
  const ShareRangeDates({
    required this.range,
    required this.start,
    required this.end,
  });

  final ShareRange range;
  final DateTime start;
  final DateTime end;

  static ShareRangeDates month(DateTime anchor) {
    final first = DateTime(anchor.year, anchor.month, 1);
    final last = DateTime(anchor.year, anchor.month + 1, 0);
    return ShareRangeDates(range: ShareRange.month, start: first, end: last);
  }

  static ShareRangeDates week(DateTime monday) {
    return ShareRangeDates(
      range: ShareRange.week,
      start: monday,
      end: DateTime(monday.year, monday.month, monday.day + 6),
    );
  }

  static ShareRangeDates custom(DateTime start, DateTime end) {
    final first = DateTime(start.year, start.month, start.day);
    final last = DateTime(end.year, end.month, end.day);
    return ShareRangeDates(
      range: ShareRange.custom,
      start: first.isAfter(last) ? last : first,
      end: first.isAfter(last) ? first : last,
    );
  }
}

class ShareRepository {
  ShareRepository({
    required DishRepository dishes,
    required MealPlanRepository plans,
  }) : _dishes = dishes,
       _plans = plans;

  final DishRepository _dishes;
  final MealPlanRepository _plans;

  Future<SharePayload> buildPayload(ShareRangeDates range) async {
    final allDishes = await _dishes.getAll();
    final plans = await _plans.getPlans(range.start, range.end);
    return buildSharePayload(
      range: range.range,
      start: range.start,
      end: range.end,
      allDishes: allDishes,
      plans: plans,
    );
  }

  Future<ShareMergePlan> prepareMerge(
    SharePayload incoming, {
    Set<String> excludedSlots = const {},
  }) async {
    final localDishes = await _dishes.getAll();
    final plans = await _plans.getPlans(incoming.start, incoming.end);
    final bySlot = <String, MealEntry>{
      for (final plan in plans)
        for (final entry in plan.entries)
          conflictKey(entry.date, entry.mealType): entry,
    };
    final result = ShareMerger.merge(
      incoming: incoming,
      localDishes: localDishes,
      localEntriesBySlot: bySlot,
      excludedSlots: excludedSlots,
    );
    return ShareMergePlan(
      incoming: incoming,
      result: result,
      excludedSlots: excludedSlots,
    );
  }

  Future<void> applyMerge(ShareMergePlan plan) async {
    for (final dish in plan.result.dishes) {
      await _dishes.save(dish);
    }
    for (final entry in plan.result.entries) {
      await _plans.upsertEntry(entry);
    }
  }
}

class ShareMergePlan {
  const ShareMergePlan({
    required this.incoming,
    required this.result,
    required this.excludedSlots,
  });

  final SharePayload incoming;
  final ShareMergeResult result;
  final Set<String> excludedSlots;
}
