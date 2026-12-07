import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:what_eating/data/services/http_share_service.dart';
import 'package:what_eating/domain/entities/dish.dart';
import 'package:what_eating/domain/entities/meal.dart';
import 'package:what_eating/domain/entities/share_payload.dart';

Dish _dish(String name, {String recipe = ''}) => Dish(
  id: name,
  name: name,
  normalizedName: name,
  recipe: recipe,
);

MealEntry _entry(DateTime date, MealType type, String dishId) =>
    MealEntry(id: '$date-$type', date: date, mealType: type, dishId: dishId);

SharePayload _payload({
  ShareRange range = ShareRange.week,
  DateTime? start,
  DateTime? end,
  List<Dish>? dishes,
  List<MealEntry>? entries,
}) {
  final s = start ?? DateTime(2026, 12, 7);
  final e = end ?? DateTime(2026, 12, 13);
  return SharePayload(
    version: SharePayload.currentVersion,
    range: range,
    start: s,
    end: e,
    dishes: dishes ?? [_dish('番茄炒蛋', recipe: '先炒蛋')],
    entries: entries ?? [_entry(s, MealType.lunch, '番茄炒蛋')],
  );
}

void main() {
  group('ShareEndpoint', () {
    test('解析应用自定义 scheme', () {
      final endpoint = ShareEndpoint.tryParse(
        'whateating://share?host=192.168.1.5&port=8080',
      );
      expect(endpoint, const ShareEndpoint(host: '192.168.1.5', port: 8080));
    });

    test('解析 http URL', () {
      expect(
        ShareEndpoint.tryParse('http://10.0.0.2:9000'),
        const ShareEndpoint(host: '10.0.0.2', port: 9000),
      );
    });

    test('拒绝无效输入', () {
      expect(ShareEndpoint.tryParse(''), isNull);
      expect(ShareEndpoint.tryParse('hello'), isNull);
      expect(ShareEndpoint.tryParse('whateating://share?host=&port=1'), isNull);
      expect(ShareEndpoint.tryParse('whateating://share?host=1.2.3.4'), isNull);
      expect(ShareEndpoint.tryParse('http://example.com'), isNull);
    });

    test('baseUrl 拼接正确', () {
      const endpoint = ShareEndpoint(host: '192.168.0.2', port: 4567);
      expect(endpoint.baseUrl, 'http://192.168.0.2:4567');
    });

    test('buildShareUri 与 tryParse 往返', () {
      final uri = buildShareUri('192.168.1.9', 1234);
      expect(
        ShareEndpoint.tryParse(uri),
        const ShareEndpoint(host: '192.168.1.9', port: 1234),
      );
    });
  });

  group('ShareServer / ShareClient', () {
    late ShareServer server;
    late ShareClient client;

    Future<void> startServer(SharePayload payload) async {
      server = await startShareServer(
        payload,
        bindAddress: InternetAddress.loopbackIPv4,
      );
      client = ShareClient(
        ShareEndpoint(host: '127.0.0.1', port: server.port),
      );
    }

    tearDown(() async {
      await server.close();
    });

    test('拉取载荷与原始数据一致', () async {
      final original = _payload();
      await startServer(original);

      final fetched = await client.fetchPayload();

      expect(fetched.version, original.version);
      expect(fetched.range, original.range);
      expect(fetched.start, original.start);
      expect(fetched.end, original.end);
      expect(fetched.dishes.single.name, '番茄炒蛋');
      expect(fetched.dishes.single.recipe, '先炒蛋');
      expect(fetched.entries.single.mealType, MealType.lunch);
    });

    test('拉取摘要', () async {
      await startServer(_payload());

      final summary = await client.fetchSummary();

      expect(summary.version, 1);
      expect(summary.range, ShareRange.week);
      expect(summary.start, DateTime(2026, 12, 7));
      expect(summary.end, DateTime(2026, 12, 13));
      expect(summary.entryCount, 1);
      expect(summary.dishCount, 1);
    });

    test('月度载荷完整往返', () async {
      final entries = [
        for (var day = 1; day <= 31; day++)
          _entry(DateTime(2026, 12, day), MealType.lunch, '番茄炒蛋'),
      ];
      await startServer(
        _payload(
          range: ShareRange.month,
          start: DateTime(2026, 12, 1),
          end: DateTime(2026, 12, 31),
          entries: entries,
        ),
      );

      final fetched = await client.fetchPayload();

      expect(fetched.range, ShareRange.month);
      expect(fetched.entries.length, 31);
      expect(fetched.entries.last.date, DateTime(2026, 12, 31));
    });

    test('中文菜名编码正确', () async {
      await startServer(
        _payload(
          dishes: [_dish('番茄炒蛋', recipe: '先打散鸡蛋，\n热油下锅。')],
          entries: [_entry(DateTime(2026, 12, 7), MealType.dinner, '番茄炒蛋')],
        ),
      );

      final fetched = await client.fetchPayload();

      expect(fetched.dishes.single.name, '番茄炒蛋');
      expect(fetched.dishes.single.recipe, contains('热油下锅'));
      expect(fetched.dishes.single.recipe, contains('\n'));
    });

    test('空载荷可往返', () async {
      await startServer(_payload(dishes: [], entries: []));

      final fetched = await client.fetchPayload();

      expect(fetched.dishes, isEmpty);
      expect(fetched.entries, isEmpty);
    });

    test('未知路径返回 404', () async {
      await startServer(_payload());
      final response = await _rawGet(server.port, '/nope');
      expect(response.status, 404);
    });

    test('关闭后无法再访问', () async {
      await startServer(_payload());
      final port = server.port;
      await server.close();
      final server2 = await startShareServer(
        _payload(),
        bindAddress: InternetAddress.loopbackIPv4,
      );
      addTearDown(server2.close);
      await expectLater(
        ShareClient(ShareEndpoint(host: '127.0.0.1', port: port)).fetchSummary(),
        throwsA(anything),
      );
    });

    test('连不上时抛异常', () async {
      const client = ShareClient(
        ShareEndpoint(host: '127.0.0.1', port: 1),
        timeout: Duration(milliseconds: 300),
      );
      await expectLater(client.fetchSummary(), throwsA(anything));
    });
  });
}

Future<({int status})> _rawGet(int port, String path) async {
  final client = HttpClient();
  try {
    final request = await client.getUrl(
      Uri.parse('http://127.0.0.1:$port$path'),
    );
    final response = await request.close();
    await response.drain<void>();
    return (status: response.statusCode);
  } finally {
    client.close(force: true);
  }
}
