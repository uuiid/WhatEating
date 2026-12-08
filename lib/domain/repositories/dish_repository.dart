import '../entities/dish.dart';

/// 菜品仓库接口：定义菜品的持久化与检索契约。
///
/// 数据层需保证按 Dish.normalizedName 去重：同名菜品返回同一实体。
abstract interface class DishRepository {
  /// 获取全部菜品。
  Future<List<Dish>> getAll();

  /// 按 ID 查询。
  Future<Dish?> getById(String id);

  /// 按归一化名称精确查找（用于去重）。
  Future<Dish?> findByNormalizedName(String normalizedName);

  /// 创建或更新菜品（含制作方法与材料）。
  Future<Dish> save(Dish dish);

  /// 智能搜索：返回与 [query] 相似的历史菜品。
  Future<List<Dish>> searchSimilar(String query, {int limit = 8});

  /// 获取全部材料实体。
  Future<List<Ingredient>> getAllIngredients();

  /// 按名称查找材料，不存在则创建。
  Future<Ingredient> ensureIngredient(String name);

  /// 智能搜索历史材料。
  Future<List<Ingredient>> searchIngredients(String query, {int limit = 8});
}
