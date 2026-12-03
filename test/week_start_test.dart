import 'package:flutter_test/flutter_test.dart';

import 'package:what_eating/presentation/controllers/week_start.dart';

void main() {
  group('mondayOf', () {
    test('周一返回自身', () {
      expect(mondayOf(DateTime(2026, 12, 7)), DateTime(2026, 12, 7));
    });

    test('周三回到本周一', () {
      expect(mondayOf(DateTime(2026, 12, 9)), DateTime(2026, 12, 7));
    });

    test('周日属于本周（周一开始）', () {
      expect(mondayOf(DateTime(2026, 12, 13)), DateTime(2026, 12, 7));
    });

    test('跨月边界', () {
      expect(mondayOf(DateTime(2026, 12, 2)), DateTime(2026, 11, 30));
    });

    test('去掉时分秒', () {
      expect(mondayOf(DateTime(2026, 12, 9, 23, 59)), DateTime(2026, 12, 7));
    });
  });
}
