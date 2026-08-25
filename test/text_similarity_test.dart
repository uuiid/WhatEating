import 'package:flutter_test/flutter_test.dart';

import 'package:what_eating/core/utils/text_similarity.dart';
import 'package:what_eating/domain/entities/dish.dart';

Dish _dish(String id, String name) =>
    Dish(id: id, name: name, normalizedName: normalizeDishName(name));

void main() {
  group('normalizeDishName', () {
    test('去除空白并转小写', () {
      expect(normalizeDishName('  番茄 炒蛋 '), '番茄炒蛋');
      expect(normalizeDishName('Beijing Duck'), 'beijingduck');
    });
  });

  group('dishNameSimilarity', () {
    test('完全相同返回 1.0', () {
      expect(dishNameSimilarity('番茄炒蛋', '番茄炒蛋'), 1.0);
    });

    test('子串匹配获得更高相似度', () {
      final exact = dishNameSimilarity('番茄炒蛋', '番茄炒蛋饭');
      final unrelated = dishNameSimilarity('番茄炒蛋', '青椒肉丝');
      expect(exact, greaterThan(unrelated));
    });
  });

  group('searchSimilarDishes', () {
    test('返回按相似度排序的候选', () {
      final dishes = [
        _dish('1', '番茄炒蛋'),
        _dish('2', '番茄蛋汤'),
        _dish('3', '青椒肉丝'),
      ];
      final result = searchSimilarDishes('番茄炒蛋', dishes, limit: 2);
      expect(result, isNotEmpty);
      expect(result.first.dish.name, '番茄炒蛋');
    });
  });
}
