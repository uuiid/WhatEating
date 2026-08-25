import '../entities/dish.dart';
import '../entities/meal.dart';

/// 一次分享的载荷：包含某天三餐计划及其引用的所有菜品（含制作方法）。
class SharePayload {
  const SharePayload({
    required this.version,
    required this.dishes,
    required this.entries,
  });

  /// 载荷协议版本，便于向后兼容。
  final int version;

  final List<Dish> dishes;
  final List<MealEntry> entries;
}

/// 分享服务接口：定义「分享到另一台手机」的传输契约。
///
/// 蓝牙是首选传输方式，但通过该接口隔离传输细节，
/// 未来可替换为其他 P2P 通道（如局域网 / NFC 握手 + 网络传输）。
abstract interface class ShareService {
  /// 分享某一天的计划（含关联菜品与制作方法）到对端设备。
  Future<void> sharePlan(DateTime date, DailyMealPlan plan, List<Dish> dishes);

  /// 监听来自其他设备的分享载荷。
  Stream<SharePayload> receive();
}
