import 'package:flutter/material.dart';

import '../../domain/entities/meal.dart';

/// 首页：以列表形式展示今天的五个餐次（早/中/晚 + 上午茶/下午茶）。
class HomePage extends StatelessWidget {
  const HomePage({super.key});

  @override
  Widget build(BuildContext context) {
    final types = MealType.values.toList()
      ..sort((a, b) => a.order.compareTo(b.order));
    return Scaffold(
      appBar: AppBar(title: const Text('今天吃什么')),
      body: ListView(
        children: [
          for (final type in types) _MealSlotTile(type: type),
        ],
      ),
    );
  }
}

class _MealSlotTile extends StatelessWidget {
  const _MealSlotTile({required this.type});

  final MealType type;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ListTile(
      leading: CircleAvatar(child: Text('${type.order + 1}')),
      title: Text(type.label, style: theme.textTheme.titleMedium),
      subtitle: const Text('点击添加菜品'),
      trailing: const Icon(Icons.add_circle_outline),
      onTap: () {
        // TODO: 打开菜品选择页，支持智能搜索历史菜名。
      },
    );
  }
}
