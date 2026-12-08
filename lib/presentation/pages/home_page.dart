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
import 'recipe_list_page.dart';
import 'week_ingredients_page.dart';
import 'week_view.dart';

class HomePage extends StatelessWidget {
  const HomePage({super.key});

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 4,
      child: const _HomeScaffold(),
    );
  }
}

class _HomeScaffold extends StatefulWidget {
  const _HomeScaffold();

  @override
  State<_HomeScaffold> createState() => _HomeScaffoldState();
}

class _HomeScaffoldState extends State<_HomeScaffold>
    with SingleTickerProviderStateMixin {
  late final TabController _controller;

  @override
  void initState() {
    super.initState();
    _controller = TabController(length: 4, initialIndex: 2, vsync: this)
      ..addListener(_onTabChanged);
  }

  void _onTabChanged() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _controller.removeListener(_onTabChanged);
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('今天吃什么'),
        actions: [
          PopupMenuButton<String>(
            icon: const Icon(Icons.ios_share),
            onSelected: (value) {
              final navigator = Navigator.of(context);
              if (value == 'send') {
                navigator.push(
                  MaterialPageRoute(builder: (_) => const ShareSendPage()),
                );
              } else if (value == 'scan') {
                navigator.push(
                  MaterialPageRoute(builder: (_) => const ShareScanPage()),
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
      body: TabSwitchScope(
        currentIndex: _controller.index,
        switchTo: (index) => _controller.animateTo(index),
        child: TabBarView(
          controller: _controller,
          physics: _controller.index == 2
              ? const NeverScrollableScrollPhysics()
              : null,
          children: const [
            RecipeListPage(),
            TodayView(),
            WeekView(),
            WeekIngredientsPage(),
          ],
        ),
      ),
      bottomNavigationBar: TabBar(
        controller: _controller,
        tabs: const [
          Tab(text: '菜谱', icon: Icon(Icons.menu_book)),
          Tab(text: '今日', icon: Icon(Icons.today)),
          Tab(text: '本周', icon: Icon(Icons.calendar_view_week)),
          Tab(text: '材料', icon: Icon(Icons.shopping_basket)),
        ],
      ),
    );
  }
}

class TodayView extends ConsumerWidget {
  const TodayView({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final planAsync = ref.watch(todayPlanProvider);
    final selected = ref.watch(selectedDateProvider);
    final types = MealType.values.toList()
      ..sort((a, b) => a.order.compareTo(b.order));

    return planAsync.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (error, _) => Center(child: Text('加载失败：$error')),
      data: (plan) => ListView(
        children: [
          if (!_isToday(selected)) _DateBanner(date: plan.date),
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

  static bool _isToday(DateTime date) {
    final now = DateTime.now();
    return date.year == now.year &&
        date.month == now.month &&
        date.day == now.day;
  }
}

class _DateBanner extends StatelessWidget {
  const _DateBanner({required this.date});

  final DateTime date;

  static const _weekdays = ['一', '二', '三', '四', '五', '六', '日'];

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Container(
      margin: const EdgeInsets.fromLTRB(12, 8, 12, 4),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: scheme.secondaryContainer,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        children: [
          Icon(Icons.event, size: 18, color: scheme.onSecondaryContainer),
          const SizedBox(width: 8),
          Text(
            '${date.year}年${date.month}月${date.day}日 '
            '周${_weekdays[date.weekday - 1]}',
            style: theme.textTheme.titleSmall?.copyWith(
              color: scheme.onSecondaryContainer,
              fontWeight: FontWeight.bold,
            ),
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
        final planRepo = ref.read(mealPlanRepositoryProvider);
        final date = ref.read(selectedDateProvider);
        final picked = await Navigator.of(
          context,
        ).push<Dish>(MaterialPageRoute(builder: (_) => const DishPickerPage()));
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

class TabSwitchScope extends InheritedWidget {
  const TabSwitchScope({
    super.key,
    required this.currentIndex,
    required this.switchTo,
    required super.child,
  });

  final int currentIndex;
  final void Function(int index) switchTo;

  static TabSwitchScope? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<TabSwitchScope>();

  @override
  bool updateShouldNotify(TabSwitchScope oldWidget) =>
      switchTo != oldWidget.switchTo ||
      currentIndex != oldWidget.currentIndex;
}
