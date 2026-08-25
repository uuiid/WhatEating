import 'package:flutter_test/flutter_test.dart';

import 'package:what_eating/app/app.dart';

void main() {
  testWidgets('首页展示五个餐次', (WidgetTester tester) async {
    await tester.pumpWidget(const WhatEatingApp());

    expect(find.text('早餐'), findsOneWidget);
    expect(find.text('午餐'), findsOneWidget);
    expect(find.text('晚餐'), findsOneWidget);
    expect(find.text('上午茶'), findsOneWidget);
    expect(find.text('下午茶'), findsOneWidget);
  });
}
