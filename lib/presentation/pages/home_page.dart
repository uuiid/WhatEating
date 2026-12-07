import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/entities/dish.dart';
import '../../domain/entities/meal.dart';
import '../controllers/providers.dart';
import '../controllers/selected_date.dart';
import 'dish_picker_page.dart';
import 'share_receive_entry_page.dart';
import 'share_receive_page.dart';
import 'share_scan_page.dart';
import 'share_send_page.dart';
import 'week_view.dart';

class HomePage extends StatelessWidget {
  const HomePage({super.key});

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('今天吃什么'),
          actions: [
            PopupMenuButton<String>(
              icon: const Icon(Icons.ios_share),
              onSelected: (value) {
                final navigator = Navigator.of(context);
                if (value == 'send') {
                  navigator.push(
                    MaterialPageRoute(
                      builder: (_) => const ShareSendPage(),
                    ),
                  );
                } else if (value == 'scan') {
                  navigator.push(
                    MaterialPageRoute(
                      builder: (_) => const ShareScanPage(),
                    ),
                  );
                } else if (value == 'receive') {
                  navigator.push(
                    MaterialPageRoute(
                      builder: (_) => const ShareReceiveEntryPage(),
                    ),
                  );
                }
              },
              itemBuilder: (_) => const [
                PopupMenuItem(value: 'send', child: Text('分享给他人')),
                PopupMenuItem(value: 'scan', child: Text('扫码接收')),
                PopupMenuItem(value: 'receive', child: Text('输入地址接收')),
              ],
            ),
          ],
        ),
        body: TabBarView(
          physics: const NeverScrollableScrollPhysics(),
          children: const [TodayView(), WeekView()],
        ),
        bottomNavigationBar: const TabBar(
          tabs: [
            Tab(text: '今日', icon: Icon(Icons.today)),
            Tab(text: '本周', icon: Icon(Icons.calendar_view_week)),
          ],
        ),
      ),
    );
  }
}

class TodayView extends ConsumerWidget {
  const TodayView({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final planAsync = ref.watch(todayPlanProvider);
    final types = MealType.values.toList()
      ..sort((a, b) => a.order.compareTo(b.order));

    return planAsync.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (error, _) => Center(child: Text('加载失败：$error')),
      data: (plan) => ListView(
        children: [
          for (final type in types)
            _MealSlotTile(
              type: type,
              entry: plan.entryFor(type),
              allDishes: ref.watch(allDishesProvider).value ?? const <Dish>[],
            ),
        ],
      ),
    );
  }
}

class _MealSlotTile extends ConsumerWidget {
  const _MealSlotTile({
    required this.type,
    required this.entry,
    required this.allDishes,
  });

  final MealType type;
  final MealEntry? entry;
  final List<Dish> allDishes;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final entry = this.entry;
    final dish = entry == null
        ? null
        : allDishes.where((d) => d.id == entry.dishId).firstOrNull;

    return ListTile(
      leading: CircleAvatar(child: Text('${type.order + 1}')),
      title: Text(type.label, style: theme.textTheme.titleMedium),
      subtitle: Text(dish?.name ?? '点击添加菜品'),
      trailing: const Icon(Icons.add_circle_outline),
      onLongPress: entry == null
          ? null
          : () async {
              await ref.read(mealPlanRepositoryProvider).removeEntry(entry.id);
              ref.read(mealPlanRevisionProvider.notifier).bump();
              ref.invalidate(todayPlanProvider);
            },
      onTap: () async {
        debugPrint('TAP ${type.label} start');
        final planRepo = ref.read(mealPlanRepositoryProvider);
        final date = ref.read(selectedDateProvider);
        final picked = await Navigator.of(
          context,
        ).push<Dish>(MaterialPageRoute(builder: (_) => const DishPickerPage()));
        debugPrint('TAP ${type.label} returned=$picked');
        if (picked == null) return;
        final me =
            entry ??
            MealEntry(
              id: '${date.millisecondsSinceEpoch}_${type.order}',
              date: date,
              mealType: type,
              dishId: picked.id,
            );
        await planRepo.upsertEntry(me.copyWith(dishId: picked.id));
        ref.read(mealPlanRevisionProvider.notifier).bump();
        ref.invalidate(todayPlanProvider);
        ref.invalidate(allDishesProvider);
      },
    );
  }
}
