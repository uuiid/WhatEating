import '../entities/dish.dart';
import '../entities/meal.dart';
import '../entities/share_payload.dart';

/// 分享服务接口：定义「分享到另一台手机」的传输契约。
///
/// 传输细节由实现隔离（局域网 HTTP、系统分享等），协议层统一走
/// [SharePayload] 的 JSON 编解码。
abstract interface class ShareService {
  /// 分享 [start] 到 [end] 之间（含首尾）的餐次安排及其引用的菜品。
  Future<void> share(DateTime start, DateTime end);

  /// 监听来自其他设备的分享载荷。
  Stream<SharePayload> receive();
}

/// 从仓库数据装配分享载荷。
SharePayload buildSharePayload({
  required ShareRange range,
  required DateTime start,
  required DateTime end,
  required List<Dish> allDishes,
  required List<DailyMealPlan> plans,
}) {
  final entries = [
    for (final plan in plans) ...plan.entries,
  ];
  final usedDishIds = entries.map((e) => e.dishId).toSet();
  return SharePayload(
    version: SharePayload.currentVersion,
    range: range,
    start: start,
    end: end,
    dishes: allDishes.where((d) => usedDishIds.contains(d.id)).toList(),
    entries: entries,
  );
}
