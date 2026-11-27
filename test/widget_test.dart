import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:what_eating/app/app.dart';
import 'package:what_eating/data/local/app_database.dart';
import 'package:what_eating/data/local/database_factory.dart';
import 'package:what_eating/presentation/controllers/providers.dart';

void main() {
  testWidgets('首页展示五个餐次', (WidgetTester tester) async {
    final db = openInMemoryDatabase();
    addTearDown(db.close);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [appDatabaseProvider.overrideWithValue(db)],
        child: const WhatEatingApp(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('早餐'), findsOneWidget);
    expect(find.text('午餐'), findsOneWidget);
    expect(find.text('晚餐'), findsOneWidget);
    expect(find.text('上午茶'), findsOneWidget);
    expect(find.text('下午茶'), findsOneWidget);
  });
}
