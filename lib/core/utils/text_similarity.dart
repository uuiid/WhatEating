import '../../domain/entities/dish.dart';

/// 菜品名称的归一化与相似度匹配工具。
///
/// 用于两个核心能力：
/// 1. 填入菜名时的智能搜索（历史相似菜名推荐）；
/// 2. 菜名去重（不同拼写 / 空格 / 大小写视为同一道菜）。

/// 归一化菜名：去除首尾空白、转小写、去掉所有空白字符。
/// 例如 "  番茄 炒蛋 " -> "番茄炒蛋"。
String normalizeDishName(String name) =>
    name.trim().toLowerCase().replaceAll(RegExp(r'\s+'), '');

/// 计算两个字符串的编辑距离（Levenshtein），仅保留上一行做内存优化。
int _levenshtein(String a, String b) {
  if (a == b) return 0;
  if (a.isEmpty) return b.length;
  if (b.isEmpty) return a.length;

  var prev = List<int>.generate(b.length + 1, (i) => i);
  var curr = List<int>.filled(b.length + 1, 0);

  for (var i = 1; i <= a.length; i++) {
    curr[0] = i;
    for (var j = 1; j <= b.length; j++) {
      final cost = a.codeUnitAt(i - 1) == b.codeUnitAt(j - 1) ? 0 : 1;
      final insert = curr[j - 1] + 1;
      final delete = prev[j] + 1;
      final replace = prev[j - 1] + cost;
      var best = insert < delete ? insert : delete;
      if (replace < best) best = replace;
      curr[j] = best;
    }
    final tmp = prev;
    prev = curr;
    curr = tmp;
  }
  return prev[b.length];
}

/// 计算两个（已归一化）菜名的相似度，返回 0.0 ~ 1.0。
double dishNameSimilarity(String a, String b) {
  if (a == b) return 1.0;
  if (a.isEmpty || b.isEmpty) return 0.0;

  final dist = _levenshtein(a, b);
  final maxLen = a.length > b.length ? a.length : b.length;
  final base = 1.0 - dist / maxLen;

  // 前缀 / 子串匹配加分，让 "番茄炒蛋" 与 "番茄炒蛋饭" 等更相关。
  var bonus = 0.0;
  if (a.startsWith(b) || b.startsWith(a)) {
    bonus = 0.15;
  } else if (a.contains(b) || b.contains(a)) {
    bonus = 0.10;
  }
  return (base + bonus).clamp(0.0, 1.0);
}

/// 一条带相似度评分的候选菜品。
class ScoredDish {
  const ScoredDish({required this.dish, required this.score});

  final Dish dish;
  final double score;
}

/// 在历史菜品中搜索与 [query] 相似的候选，按相似度降序返回。
List<ScoredDish> searchSimilarDishes(
  String query,
  List<Dish> dishes, {
  int limit = 8,
  double minScore = 0.3,
}) {
  final normalizedQuery = normalizeDishName(query);
  if (normalizedQuery.isEmpty) return const [];

  final scored = <ScoredDish>[];
  for (final dish in dishes) {
    final score = dishNameSimilarity(
      normalizedQuery,
      normalizeDishName(dish.name),
    );
    if (score >= minScore) {
      scored.add(ScoredDish(dish: dish, score: score));
    }
  }
  scored.sort((a, b) => b.score.compareTo(a.score));
  return scored.take(limit).toList();
}
