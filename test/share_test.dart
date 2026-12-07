import 'package:flutter_test/flutter_test.dart';
import 'package:what_eating/domain/entities/dish.dart';
import 'package:what_eating/domain/entities/meal.dart';
import 'package:what_eating/domain/entities/share_payload.dart';
import 'package:what_eating/domain/services/share_merger.dart';
import 'package:what_eating/domain/services/share_service.dart';

Dish _dish(String name, {String recipe = '', List<String> tags = const []}) =>
    Dish(id: name, name: name, normalizedName: name, recipe: recipe, tags: tags);

MealEntry _entry(
  String id,
  DateTime date,
  MealType type,
  String dishId, {
  String note = '',
}) => MealEntry(
  id: id,
  date: date,
  mealType: type,
  dishId: dishId,
  note: note,
);

SharePayload _payload({
  ShareRange range = ShareRange.month,
  DateTime? start,
  DateTime? end,
  List<Dish> dishes = const [],
  List<MealEntry> entries = const [],
  int version = SharePayload.currentVersion,
}) => SharePayload(
  version: version,
  range: range,
  start: start ?? DateTime(2026, 12, 1),
  end: end ?? DateTime(2026, 12, 31),
  dishes: dishes,
  entries: entries,
);

void main() {
  group('SharePayload JSON', () {
    test('往返编解码保持全部字段', () {
      final dish = Dish(
        id: '番茄炒蛋',
        name: '番茄炒蛋',
        normalizedName: '番茄炒蛋',
        recipe: '先炒蛋再放番茄',
        tags: const ['家常菜'],
        createdAt: DateTime(2026, 12, 1, 10, 30),
      );
      final entry = _entry('e1', DateTime(2026, 12, 7), MealType.lunch, '番茄炒蛋', note: '少油');
      final original = _payload(range: ShareRange.week, dishes: [dish], entries: [entry]);

      final restored = SharePayload.fromJson(original.toJson());

      expect(restored.version, original.version);
      expect(restored.range, ShareRange.week);
      expect(restored.start, DateTime(2026, 12, 1));
      expect(restored.end, DateTime(2026, 12, 31));
      expect(restored.dishes.single.name, '番茄炒蛋');
      expect(restored.dishes.single.recipe, '先炒蛋再放番茄');
      expect(restored.dishes.single.tags, ['家常菜']);
      expect(restored.dishes.single.createdAt, DateTime(2026, 12, 1, 10, 30));
      expect(restored.entries.single.mealType, MealType.lunch);
      expect(restored.entries.single.note, '少油');
      expect(restored.entries.single.date, DateTime(2026, 12, 7));
    });

    test('日期按 yyyy-MM-dd 编码', () {
      final json = _payload(start: DateTime(2026, 3, 5), end: DateTime(2026, 3, 11)).toJson();
      expect(json['start'], '2026-03-05');
      expect(json['end'], '2026-03-11');
    });

    test('拒绝高于当前版本的载荷', () {
      final json = _payload().toJson()..['version'] = 99;
      expect(
        () => SharePayload.fromJson(json),
        throwsA(isA<FormatException>()),
      );
    });

    test('缺少 version 时拒绝', () {
      final json = _payload().toJson()..remove('version');
      expect(() => SharePayload.fromJson(json), throwsA(isA<FormatException>()));
    });

    test('缺少 dishes 或 entries 时拒绝', () {
      final json = _payload().toJson()..remove('entries');
      expect(() => SharePayload.fromJson(json), throwsA(isA<FormatException>()));
    });

    test('空载荷可往返', () {
      final restored = SharePayload.fromJson(_payload().toJson());
      expect(restored.dishes, isEmpty);
      expect(restored.entries, isEmpty);
    });
  });

  group('buildSharePayload', () {
    test('只包含区间内引用到的菜品', () {
      final used = _dish('番茄炒蛋');
      final unused = _dish('青椒肉丝');
      final payload = buildSharePayload(
        range: ShareRange.month,
        start: DateTime(2026, 12, 1),
        end: DateTime(2026, 12, 31),
        allDishes: [used, unused],
        plans: [
          DailyMealPlan(
            date: DateTime(2026, 12, 7),
            entries: [_entry('e1', DateTime(2026, 12, 7), MealType.lunch, '番茄炒蛋')],
          ),
        ],
      );

      expect(payload.dishes.map((d) => d.id), ['番茄炒蛋']);
      expect(payload.entries.length, 1);
      expect(payload.range, ShareRange.month);
    });

    test('多天条目被摊平', () {
      final payload = buildSharePayload(
        range: ShareRange.week,
        start: DateTime(2026, 12, 7),
        end: DateTime(2026, 12, 13),
        allDishes: [_dish('番茄炒蛋')],
        plans: [
          DailyMealPlan(
            date: DateTime(2026, 12, 7),
            entries: [_entry('e1', DateTime(2026, 12, 7), MealType.lunch, '番茄炒蛋')],
          ),
          DailyMealPlan(
            date: DateTime(2026, 12, 8),
            entries: [_entry('e2', DateTime(2026, 12, 8), MealType.dinner, '番茄炒蛋')],
          ),
        ],
      );

      expect(payload.entries.length, 2);
      expect(payload.dishes.length, 1);
    });
  });

  group('ShareMerger', () {
    final day = DateTime(2026, 12, 7);

    test('无冲突时全部导入', () {
      final result = ShareMerger.merge(
        incoming: _payload(
          dishes: [_dish('番茄炒蛋')],
          entries: [_entry('e1', day, MealType.lunch, '番茄炒蛋')],
        ),
        localDishes: const [],
        localEntriesBySlot: const {},
      );

      expect(result.conflicts, isEmpty);
      expect(result.entries.length, 1);
      expect(result.dishes.length, 1);
    });

    test('默认覆盖本地已有餐次并报告冲突', () {
      final result = ShareMerger.merge(
        incoming: _payload(
          dishes: [_dish('番茄炒蛋'), _dish('青椒肉丝')],
          entries: [_entry('e1', day, MealType.lunch, '番茄炒蛋')],
        ),
        localDishes: [_dish('青椒肉丝')],
        localEntriesBySlot: {
          conflictKey(day, MealType.lunch): _entry('local', day, MealType.lunch, '青椒肉丝'),
        },
      );

      expect(result.conflicts.length, 1);
      expect(result.conflicts.single.localDishName, '青椒肉丝');
      expect(result.conflicts.single.incomingDishName, '番茄炒蛋');
      expect(result.entries.single.dishId, '番茄炒蛋');
    });

    test('取消勾选的冲突不覆盖', () {
      final key = conflictKey(day, MealType.lunch);
      final result = ShareMerger.merge(
        incoming: _payload(
          dishes: [_dish('番茄炒蛋'), _dish('青椒肉丝')],
          entries: [_entry('e1', day, MealType.lunch, '番茄炒蛋')],
        ),
        localDishes: [_dish('青椒肉丝')],
        localEntriesBySlot: {
          key: _entry('local', day, MealType.lunch, '青椒肉丝'),
        },
        excludedSlots: {key},
      );

      expect(result.conflicts.length, 1);
      expect(result.entries, isEmpty);
    });

    test('部分取消勾选只跳过对应餐次', () {
      final lunch = conflictKey(day, MealType.lunch);
      final dinner = conflictKey(day, MealType.dinner);
      final result = ShareMerger.merge(
        incoming: _payload(
          dishes: [_dish('番茄炒蛋')],
          entries: [
            _entry('e1', day, MealType.lunch, '番茄炒蛋'),
            _entry('e2', day, MealType.dinner, '番茄炒蛋'),
          ],
        ),
        localDishes: [_dish('番茄炒蛋')],
        localEntriesBySlot: {
          lunch: _entry('l1', day, MealType.lunch, '番茄炒蛋'),
          dinner: _entry('l2', day, MealType.dinner, '番茄炒蛋'),
        },
        excludedSlots: {lunch},
      );

      expect(result.conflicts.length, 2);
      expect(result.entries.single.mealType, MealType.dinner);
    });

    test('本地已有非空配方时保留本地且不写入', () {
      final result = ShareMerger.merge(
        incoming: _payload(
          dishes: [_dish('番茄炒蛋', recipe: '来源做法')],
          entries: [_entry('e1', day, MealType.lunch, '番茄炒蛋')],
        ),
        localDishes: [_dish('番茄炒蛋', recipe: '本地做法')],
        localEntriesBySlot: const {},
      );

      expect(result.dishes, isEmpty);
    });

    test('本地制作方法为空时采用来源做法', () {
      final result = ShareMerger.merge(
        incoming: _payload(
          dishes: [_dish('番茄炒蛋', recipe: '来源做法')],
          entries: [_entry('e1', day, MealType.lunch, '番茄炒蛋')],
        ),
        localDishes: [_dish('番茄炒蛋')],
        localEntriesBySlot: const {},
      );

      expect(result.dishes.single.recipe, '来源做法');
    });

    test('配方与标签均无变化时不重复写入', () {
      final result = ShareMerger.merge(
        incoming: _payload(
          dishes: [_dish('番茄炒蛋', recipe: '本地做法')],
          entries: [_entry('e1', day, MealType.lunch, '番茄炒蛋')],
        ),
        localDishes: [_dish('番茄炒蛋', recipe: '本地做法')],
        localEntriesBySlot: const {},
      );

      expect(result.dishes, isEmpty);
    });

    test('只写入来源新增的菜品', () {
      final result = ShareMerger.merge(
        incoming: _payload(
          dishes: [_dish('番茄炒蛋', recipe: '本地做法'), _dish('青椒肉丝')],
          entries: [
            _entry('e1', day, MealType.lunch, '番茄炒蛋'),
            _entry('e2', day, MealType.dinner, '青椒肉丝'),
          ],
        ),
        localDishes: [
          _dish('番茄炒蛋', recipe: '本地做法'),
          _dish('红烧肉', recipe: '与本次无关'),
        ],
        localEntriesBySlot: const {},
      );

      expect(result.dishes.length, 1);
      expect(result.dishes.single.id, '青椒肉丝');
    });

    test('来源 dishId 映射到本地同名实体 id', () {
      final localDish = Dish(
        id: 'local-uuid',
        name: '番茄炒蛋',
        normalizedName: '番茄炒蛋',
      );
      final result = ShareMerger.merge(
        incoming: _payload(
          dishes: [_dish('番茄炒蛋')],
          entries: [_entry('e1', day, MealType.lunch, '番茄炒蛋')],
        ),
        localDishes: [localDish],
        localEntriesBySlot: const {},
      );

      expect(result.entries.single.dishId, 'local-uuid');
    });
  });
}
