import 'package:flutter_test/flutter_test.dart';
import 'package:what_eating/data/local/database_factory.dart';

void main() {
  test('内存库能立即查询', () async {
    final db = openInMemoryDatabase();
    final rows = await db.select(db.dishes).get();
    // ignore: avoid_print
    print('memory rows=${rows.length}');
    await db.close();
  });

  test('LazyDatabase 路径解析是否会挂起', () async {
    final query = openAppQuery();
    try {
      final rows = await query.ensureOpen(dbLog).then((_) async {
        // ignore: avoid_print
        print('ensureOpen ok');
        return 0;
      }).timeout(const Duration(seconds: 5));
      // ignore: avoid_print
      print('ok rows=$rows');
    } catch (e) {
      // ignore: avoid_print
      print('>>> 失败: $e');
    }
  });
}
