/// 菜品实体：App 中的核心领域对象。
///
/// 关键设计：同一道菜（按归一化名称去重）在全局只存在一个 Dish 实体，
/// 制作方法等属性保存在实体上，所有引用它的餐次自动共享同一份数据。
class Dish {
  const Dish({
    required this.id,
    required this.name,
    required this.normalizedName,
    this.recipe = '',
    this.ingredients = '',
    this.tags = const [],
    this.createdAt,
  });

  /// 全局唯一 ID（由数据层生成）。
  final String id;

  /// 菜名（原始输入，用于展示）。
  final String name;

  /// 归一化后的菜名，用于去重与相似度匹配（小写、无空白）。
  final String normalizedName;

  /// 制作方法，由用户填写，在菜品详情页查看/编辑。
  final String recipe;

  /// 所需材料，由用户填写，每行一样。
  final String ingredients;

  /// 可选标签，例如 "家常菜"、"辣"。
  final List<String> tags;

  final DateTime? createdAt;

  Dish copyWith({
    String? name,
    String? normalizedName,
    String? recipe,
    String? ingredients,
    List<String>? tags,
    DateTime? createdAt,
  }) {
    return Dish(
      id: id,
      name: name ?? this.name,
      normalizedName: normalizedName ?? this.normalizedName,
      recipe: recipe ?? this.recipe,
      ingredients: ingredients ?? this.ingredients,
      tags: tags ?? this.tags,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  @override
  bool operator ==(Object other) => other is Dish && other.id == id;

  @override
  int get hashCode => id.hashCode;

  @override
  String toString() => 'Dish($id, $name)';
}
