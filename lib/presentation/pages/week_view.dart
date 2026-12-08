import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/entities/dish.dart';
import '../../domain/entities/meal.dart';
import '../controllers/providers.dart';
import '../controllers/selected_date.dart';
import '../controllers/week_start.dart';
import 'dish_picker_page.dart';
import 'home_page.dart';

const _weekdayLabels = ['一', '二', '三', '四', '五', '六', '日'];

const _mainColumns = [MealType.lunch, MealType.dinner, MealType.afternoonTea];
const _foldedColumns = [MealType.breakfast, MealType.morningTea];

class WeekView extends ConsumerStatefulWidget {
  const WeekView({super.key});

  @override
  ConsumerState<WeekView> createState() => _WeekViewState();
}

class _WeekViewState extends ConsumerState<WeekView> {
  static const _pageCount = 3;
  static const _middlePage = 1;

  final PageController _pageController = PageController(
    initialPage: _middlePage,
  );
  bool _animating = false;
  Timer? _unlockTimer;

  @override
  void dispose() {
    _unlockTimer?.cancel();
    _pageController.dispose();
    super.dispose();
  }

  void _shift(int weeks) {
    if (_animating) return;
    final target = _middlePage + weeks;
    if (target < 0 || target >= _pageCount) return;
    _animating = true;
    _unlockTimer?.cancel();
    _unlockTimer = Timer(const Duration(milliseconds: 300), _unlock);
    ref.read(weekStartProvider.notifier).shift(weeks);
    _pageController
        .animateToPage(
          target,
          duration: const Duration(milliseconds: 260),
          curve: Curves.easeOutCubic,
        )
        .then((_) => _unlock());
  }

  void _unlock() {
    _unlockTimer?.cancel();
    _unlockTimer = null;
    if (!mounted) return;
    if (_pageController.hasClients) {
      _pageController.jumpToPage(_middlePage);
    }
    if (_animating) setState(() => _animating = false);
  }

  @override
  Widget build(BuildContext context) {
    final days = ref.watch(weekDaysProvider);
    final plansAsync = ref.watch(weekPlansProvider);
    final selected = ref.watch(selectedDateProvider);
    final theme = Theme.of(context);

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          child: Row(
            children: [
              IconButton(
                icon: const Icon(Icons.chevron_left),
                tooltip: '上一周',
                onPressed: () => _shift(-1),
              ),
              Expanded(
                child: Text(
                  '${days.first.year}年${days.first.month}月${days.first.day}日'
                  ' - '
                  '${days.last.month}月${days.last.day}日',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.titleSmall,
                ),
              ),
              IconButton(
                icon: const Icon(Icons.chevron_right),
                tooltip: '下一周',
                onPressed: () => _shift(1),
              ),
            ],
          ),
        ),
        Expanded(
          child: plansAsync.when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (error, _) => Center(child: Text('加载失败：$error')),
            data: (plans) {
              final byDay = {
                for (final plan in plans)
                  DateTime(plan.date.year, plan.date.month, plan.date.day):
                      plan,
              };
              final dishNames = {
                for (final dish
                    in ref.watch(allDishesProvider).value ?? const <Dish>[])
                  dish.id: dish.name,
              };

              String? dishFor(DailyMealPlan? plan, MealType type) {
                final entry = plan?.entryFor(type);
                if (entry == null) return null;
                return dishNames[entry.dishId] ?? entry.dishId;
              }

              return PageView.builder(
                controller: _pageController,
                physics: _animating
                    ? const NeverScrollableScrollPhysics()
                    : const PageScrollPhysics(),
                itemCount: _pageCount,
                onPageChanged: (page) {
                  if (_animating) return;
                  final delta = page - _middlePage;
                  if (delta == 0) return;
                  _shift(delta);
                },
                itemBuilder: (context, index) => Column(
                  children: [
                    _HeaderRow(types: _mainColumns),
                    for (var i = 0; i < days.length; i++)
                      _DayRow(
                        outer: context,
                        ref: ref,
                        day: days[i],
                        weekdayLabel: _weekdayLabels[i],
                        plan: byDay[days[i]],
                        dishFor: dishFor,
                        isSelected: _sameDay(days[i], selected),
                        isToday: _isToday(days[i]),
                      ),
                    Expanded(
                      child: _TabSwipeArea(
                        onSwipe: (delta) {
                          final scope = TabSwitchScope.maybeOf(context);
                          if (scope == null) return;
                          final target = scope.currentIndex + delta;
                          if (target < 0 || target > 3) return;
                          scope.switchTo(target);
                        },
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  static bool _sameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  static bool _isToday(DateTime day) => _sameDay(day, DateTime.now());
}

class _HeaderRow extends StatelessWidget {
  const _HeaderRow({required this.types});

  final List<MealType> types;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 10),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest,
        border: Border(bottom: BorderSide(color: scheme.outlineVariant)),
      ),
      child: Row(
        children: [
          SizedBox(
            width: 72,
            child: Text(
              '日期/早餐',
              textAlign: TextAlign.center,
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
          ),
          for (final type in types)
            Expanded(
              child: Text(
                type.label,
                textAlign: TextAlign.center,
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
            ),
        ],
      ),
    );
  }
}

class _DayRow extends StatelessWidget {
  const _DayRow({
    required this.outer,
    required this.ref,
    required this.day,
    required this.weekdayLabel,
    required this.plan,
    required this.dishFor,
    required this.isSelected,
    required this.isToday,
  });

  final BuildContext outer;
  final WidgetRef ref;
  final DateTime day;
  final String weekdayLabel;
  final DailyMealPlan? plan;
  final String? Function(DailyMealPlan?, MealType) dishFor;
  final bool isSelected;
  final bool isToday;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    final folded = <String>[
      for (final type in _foldedColumns)
        if (dishFor(plan, type) case final dish?) dish,
    ];

    return Container(
      decoration: BoxDecoration(
        color: isSelected ? scheme.primaryContainer : null,
        border: Border(bottom: BorderSide(color: scheme.outlineVariant)),
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 56),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: 72,
              child: InkWell(
                onTap: () {
                  ref.read(selectedDateProvider.notifier).set(day);
                  TabSwitchScope.maybeOf(outer)?.switchTo(1);
                },
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 8,
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '周$weekdayLabel',
                        style: theme.textTheme.labelMedium?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                      Text(
                        '${day.month}/${day.day}',
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.bold,
                          color: isSelected ? scheme.onPrimaryContainer : null,
                        ),
                      ),
                      if (folded.isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.only(top: 2),
                          child: Text(
                            folded.join('\n'),
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: scheme.outline,
                              height: 1.2,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
            for (final type in _mainColumns)
              Expanded(
                child: _DishCell(
                  dish: dishFor(plan, type),
                  isSelected: isSelected,
                  isToday: isToday,
                  onTap: () => _pickDish(context, type),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Future<void> _pickDish(BuildContext context, MealType type) async {
    final existing = plan?.entryFor(type);
    final picked = await Navigator.of(context).push<Dish>(
      MaterialPageRoute(builder: (_) => const DishPickerPage()),
    );
    if (picked == null) return;

    final planRepo = ref.read(mealPlanRepositoryProvider);
    final dishRepo = ref.read(dishRepositoryProvider);
    await dishRepo.save(picked);

    final entry =
        existing ??
        MealEntry(
          id: '${day.millisecondsSinceEpoch}_${type.order}',
          date: day,
          mealType: type,
          dishId: picked.id,
        );
    await planRepo.upsertEntry(entry.copyWith(dishId: picked.id));

    ref.read(mealPlanRevisionProvider.notifier).bump();
    ref.invalidate(weekPlansProvider);
    ref.invalidate(todayPlanProvider);
    ref.invalidate(allDishesProvider);
  }
}

class _DishCell extends StatelessWidget {
  const _DishCell({
    required this.dish,
    required this.isSelected,
    required this.isToday,
    required this.onTap,
  });

  final String? dish;
  final bool isSelected;
  final bool isToday;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final text = dish;

    if (text == null) {
      return InkWell(
        onTap: onTap,
        child: Center(
          child: Text(
            '—',
            textAlign: TextAlign.center,
            style: theme.textTheme.labelSmall?.copyWith(color: scheme.outline),
          ),
        ),
      );
    }

    return InkWell(
      onTap: onTap,
      child: Container(
        constraints: const BoxConstraints(minHeight: 56),
        alignment: Alignment.center,
        child: Container(
          height: 36,
          width: double.infinity,
          margin: const EdgeInsets.symmetric(horizontal: 3),
          padding: const EdgeInsets.symmetric(horizontal: 4),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: isSelected
                ? scheme.primary.withValues(alpha: 0.15)
                : isToday
                ? scheme.secondaryContainer.withValues(alpha: 0.5)
                : scheme.surfaceContainerLow,
            borderRadius: BorderRadius.circular(6),
          ),
          child: Text(
            text,
            textAlign: TextAlign.center,
            softWrap: true,
            style: theme.textTheme.bodySmall,
          ),
        ),
      ),
    );
  }
}

class _TabSwipeArea extends StatelessWidget {
  const _TabSwipeArea({required this.onSwipe});

  final void Function(int delta) onSwipe;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onHorizontalDragEnd: (details) {
        final velocity = details.primaryVelocity ?? 0;
        if (velocity.abs() > 0) {
          onSwipe(velocity < 0 ? 1 : -1);
        }
      },
      child: const SizedBox.expand(),
    );
  }
}
