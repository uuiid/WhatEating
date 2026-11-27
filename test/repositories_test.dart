import 'package:flutter_test/flutter_test.dart';
import 'package:what_eating/core/utils/text_similarity.dart';
import 'package:what_eating/data/local/app_database.dart' as db;
import 'package:what_eating/data/local/database_factory.dart';
import 'package:what_eating/data/repositories/drift_dish_repository.dart';
import 'package:what_eating/data/repositories/drift_meal_plan_repository.dart';
import 'package:what_eating/domain/entities/dish.dart';
import 'package:what_eating/domain/entities/meal.dart';

Dish _newDish(String name, {String recipe = '', List<String> tags = const []}) {
  final normalized = normalizeDishName(name);
  return Dish(
    id: normalized,
    name: name,
    normalizedName: normalized,
    recipe: recipe,
    tags: tags,
  );
}

void main() {
  late db.AppDatabase database;
  late DriftDishRepository dishes;
  late DriftMealPlanRepository plans;

  setUp(() {
    database = openInMemoryDatabase();
    dishes = DriftDishRepository(database);
    plans = DriftMealPlanRepository(database);
  });

  tearDown(() => database.close());

  group('DriftDishRepository', () {
    test('保存后可按 ID 与归一化名称读回', () async {
      final saved = await dishes.save(_newDish('番茄炒蛋', recipe: '先炒蛋'));
      expect(saved.id, '番茄炒蛋');

      final byId = await dishes.getById('番茄炒蛋');
      expect(byId?.name, '番茄炒蛋');
      expect(byId?.recipe, '先炒蛋');

      final byName = await dishes.findByNormalizedName('番茄炒蛋');
      expect(byName?.id, saved.id);
    });

    test('同名不同拼写复用同一实体', () async {
      final first = await dishes.save(_newDish('番茄炒蛋', recipe: '先炒蛋'));
      final second = await dishes.save(_newDish(' 番茄 炒蛋 '));

      expect(second.id, first.id);
      expect((await dishes.getAll()).length, 1);
    });

    test('空配方不覆盖已有配方', () async {
      await dishes.save(_newDish('番茄炒蛋', recipe: '先炒蛋'));
      final updated = await dishes.save(_newDish('番茄炒蛋'));
      expect(updated.recipe, '先炒蛋');
    });

    test('标签与创建时间可往返', () async {
      final created = DateTime.fromMillisecondsSinceEpoch(1700000000000);
      await dishes.save(
        Dish(
          id: 'x',
          name: '青椒肉丝',
          normalizedName: '青椒肉丝',
          tags: const ['家常菜', '辣'],
          createdAt: created,
        ),
      );
      final loaded = await dishes.getById('x');
      expect(loaded?.tags, ['家常菜', '辣']);
      expect(loaded?.createdAt, created);
    });

    test('searchSimilar 返回相似候选', () async {
      await dishes.save(_newDish('番茄炒蛋'));
      await dishes.save(_newDish('番茄蛋汤'));
      await dishes.save(_newDish('青椒肉丝'));

      final result = await dishes.searchSimilar('番茄炒蛋', limit: 2);
      expect(result.first.name, '番茄炒蛋');
      expect(result.length, lessThanOrEqualTo(2));

      expect(await dishes.searchSimilar('   '), isEmpty);
    });
  });

  group('DriftMealPlanRepository', () {
    test('upsertEntry 后 getPlan 按餐次排序返回', () async {
      await dishes.save(_newDish('番茄炒蛋'));
      final date = DateTime(2026, 11, 27);

      await plans.upsertEntry(
        MealEntry(
          id: 'e2',
          date: date,
          mealType: MealType.dinner,
          dishId: '番茄炒蛋',
        ),
      );
      await plans.upsertEntry(
        MealEntry(
          id: 'e1',
          date: date,
          mealType: MealType.breakfast,
          dishId: '番茄炒蛋',
        ),
      );

      final plan = await plans.getPlan(DateTime(2026, 11, 27, 9, 30));
      expect(plan.entries.map((e) => e.mealType), [
        MealType.breakfast,
        MealType.dinner,
      ]);
      expect(plan.entryFor(MealType.breakfast)?.id, 'e1');
      expect(plan.entryFor(MealType.lunch), isNull);
    });

    test('同一餐次重复填写会替换旧条目', () async {
      await dishes.save(_newDish('番茄炒蛋'));
      await dishes.save(_newDish('青椒肉丝'));
      final date = DateTime(2026, 11, 27);

      await plans.upsertEntry(
        MealEntry(
          id: 'e1',
          date: date,
          mealType: MealType.lunch,
          dishId: '番茄炒蛋',
        ),
      );
      await plans.upsertEntry(
        MealEntry(
          id: 'e2',
          date: date,
          mealType: MealType.lunch,
          dishId: '青椒肉丝',
        ),
      );

      final plan = await plans.getPlan(date);
      expect(plan.entries.length, 1);
      expect(plan.entries.single.dishId, '青椒肉丝');
    });

    test('removeEntry 删除指定条目', () async {
      await dishes.save(_newDish('番茄炒蛋'));
      final date = DateTime(2026, 11, 27);
      await plans.upsertEntry(
        MealEntry(
          id: 'e1',
          date: date,
          mealType: MealType.lunch,
          dishId: '番茄炒蛋',
        ),
      );
      await plans.removeEntry('e1');
      expect((await plans.getPlan(date)).entries, isEmpty);
    });

    test('moveEntry 修改日期与餐次（日历拖拽）', () async {
      await dishes.save(_newDish('番茄炒蛋'));
      await plans.upsertEntry(
        MealEntry(
          id: 'e1',
          date: DateTime(2026, 11, 27),
          mealType: MealType.breakfast,
          dishId: '番茄炒蛋',
        ),
      );

      await plans.moveEntry('e1', DateTime(2026, 11, 28), MealType.dinner);

      expect((await plans.getPlan(DateTime(2026, 11, 27))).entries, isEmpty);
      final moved = await plans.getPlan(DateTime(2026, 11, 28));
      expect(moved.entries.single.mealType, MealType.dinner);
    });

    test('moveEntry 到已占用餐次时不残留重复', () async {
      await dishes.save(_newDish('番茄炒蛋'));
      await dishes.save(_newDish('青椒肉丝'));
      final date = DateTime(2026, 11, 27);

      await plans.upsertEntry(
        MealEntry(
          id: 'e1',
          date: date,
          mealType: MealType.breakfast,
          dishId: '番茄炒蛋',
        ),
      );
      await plans.upsertEntry(
        MealEntry(
          id: 'e2',
          date: date,
          mealType: MealType.lunch,
          dishId: '青椒肉丝',
        ),
      );

      await plans.moveEntry('e1', date, MealType.lunch);

      final plan = await plans.getPlan(date);
      expect(plan.entries.where((e) => e.mealType == MealType.lunch).length, 1);
    });
  });
}
