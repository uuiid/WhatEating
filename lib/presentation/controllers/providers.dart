import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/entities/dish.dart';
import '../../domain/entities/meal.dart';
import '../../domain/repositories/dish_repository.dart';
import '../../domain/repositories/meal_plan_repository.dart';
import '../../data/local/app_database.dart' as db;
import '../../data/local/database_factory.dart';
import '../../data/repositories/drift_dish_repository.dart';
import '../../data/repositories/drift_meal_plan_repository.dart';
import '../../data/repositories/share_repository.dart';
import 'selected_date.dart';
import 'week_start.dart';

final appDatabaseProvider = Provider<db.AppDatabase>((ref) {
  final database = db.AppDatabase(openAppQuery());
  ref.onDispose(database.close);
  return database;
});

final dishRepositoryProvider = Provider<DishRepository>(
  (ref) => DriftDishRepository(ref.watch(appDatabaseProvider)),
);

final mealPlanRepositoryProvider = Provider<MealPlanRepository>(
  (ref) => DriftMealPlanRepository(ref.watch(appDatabaseProvider)),
);

final mealPlanRevisionProvider = NotifierProvider<MealPlanRevision, int>(
  MealPlanRevision.new,
);

class MealPlanRevision extends Notifier<int> {
  @override
  int build() => 0;

  void bump() => state = state + 1;
}

final todayPlanProvider = FutureProvider<DailyMealPlan>((ref) {
  final date = ref.watch(selectedDateProvider);
  return ref.watch(mealPlanRepositoryProvider).getPlan(date);
});

final weekPlansProvider = FutureProvider<List<DailyMealPlan>>((ref) {
  final days = ref.watch(weekDaysProvider);
  ref.watch(mealPlanRevisionProvider);
  return ref.watch(mealPlanRepositoryProvider).getPlans(days.first, days.last);
});

final allDishesProvider = FutureProvider<List<Dish>>(
  (ref) => ref.watch(dishRepositoryProvider).getAll(),
);

final allIngredientsProvider = FutureProvider<List<Ingredient>>(
  (ref) => ref.watch(dishRepositoryProvider).getAllIngredients(),
);

final ingredientSuggestionsProvider =
    FutureProvider.family<List<Ingredient>, String>((ref, query) async {
      if (query.trim().isEmpty) return const <Ingredient>[];
      return ref.watch(dishRepositoryProvider).searchIngredients(query);
    });

final similarDishesProvider = FutureProvider.family<List<Dish>, String>((
  ref,
  query,
) async {
  if (query.trim().isEmpty) return const <Dish>[];
  return ref.watch(dishRepositoryProvider).searchSimilar(query);
});

final shareRepositoryProvider = Provider<ShareRepository>(
  (ref) => ShareRepository(
    dishes: ref.watch(dishRepositoryProvider),
    plans: ref.watch(mealPlanRepositoryProvider),
  ),
);
