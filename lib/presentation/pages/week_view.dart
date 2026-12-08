import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/entities/dish.dart';
import '../../domain/entities/meal.dart';
import '../controllers/providers.dart';
import '../controllers/selected_date.dart';
import '../controllers/week_start.dart';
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
  int _direction = 1;
  String _currentWeekKey = '';

  void _shift(int weeks) {
    setState(() => _direction = weeks);
    ref.read(weekStartProvider.notifier).shift(weeks);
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

              final header = _HeaderRow(types: _mainColumns);

              _currentWeekKey = days.first.toIso8601String();
              final table = Column(
                key: ValueKey(_currentWeekKey),
                children: [
                  header,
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
                ],
              );

              return Column(
                children: [
                  _WeekSwipeArea(
                    onShift: _shift,
                    child: AnimatedSwitcher(
                      duration: const Duration(milliseconds: 260),
                      switchInCurve: Curves.easeOutCubic,
                      switchOutCurve: Curves.easeInCubic,
                      transitionBuilder: (child, animation) {
                        final enteringKey = ValueKey(_currentWeekKey);
                        final entering = child.key == enteringKey;
                        final from = entering
                            ? Offset(_direction.toDouble(), 0)
                            : Offset(-_direction.toDouble(), 0);
                        final curved = CurvedAnimation(
                          parent: animation,
                          curve: entering
                              ? Curves.easeOutCubic
                              : Curves.easeInCubic,
                        );
                        return ClipRect(
                          child: SlideTransition(
                            position: Tween<Offset>(
                              begin: from,
                              end: Offset.zero,
                            ).animate(curved),
                            child: child,
                          ),
                        );
                      },
                      layoutBuilder: (current, previous) => Stack(
                        alignment: Alignment.topCenter,
                        children: [
                          for (final child in previous) child,
                          if (current != null) current,
                        ],
                      ),
                      child: table,
                    ),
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
      child: InkWell(
        onTap: () {
          ref.read(selectedDateProvider.notifier).set(day);
          final controller = DefaultTabController.maybeOf(outer);
          if (controller != null && controller.index != 0) {
            controller.animateTo(0);
          }
        },
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 56),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: 72,
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 8,
                  ),
                  child: Column(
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
              for (final type in _mainColumns)
                Expanded(
                  child: _DishCell(
                    dish: dishFor(plan, type),
                    isSelected: isSelected,
                    isToday: isToday,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DishCell extends StatelessWidget {
  const _DishCell({
    required this.dish,
    required this.isSelected,
    required this.isToday,
  });

  final String? dish;
  final bool isSelected;
  final bool isToday;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final text = dish;

    if (text == null) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Text(
          '—',
          textAlign: TextAlign.center,
          style: theme.textTheme.labelSmall?.copyWith(color: scheme.outline),
        ),
      );
    }

    return Container(
      margin: const EdgeInsets.all(2),
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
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
    );
  }
}


class _WeekSwipeArea extends StatefulWidget {
  const _WeekSwipeArea({required this.onShift, required this.child});

  final void Function(int weeks) onShift;
  final Widget child;

  @override
  State<_WeekSwipeArea> createState() => _WeekSwipeAreaState();
}

class _WeekSwipeAreaState extends State<_WeekSwipeArea> {
  Offset? _start;

  @override
  Widget build(BuildContext context) {
    return Listener(
      behavior: HitTestBehavior.translucent,
      onPointerDown: (event) => _start = event.position,
      onPointerUp: (event) {
        final start = _start;
        _start = null;
        if (start == null) return;
        final delta = event.position - start;
        if (delta.dx.abs() < 60 || delta.dx.abs() < delta.dy.abs()) return;
        widget.onShift(delta.dx < 0 ? 1 : -1);
      },
      onPointerCancel: (_) => _start = null,
      child: widget.child,
    );
  }
}

class _TabSwipeArea extends StatefulWidget {
  const _TabSwipeArea({required this.onSwipe});

  final void Function(int delta) onSwipe;

  @override
  State<_TabSwipeArea> createState() => _TabSwipeAreaState();
}

class _TabSwipeAreaState extends State<_TabSwipeArea> {
  Offset? _start;

  @override
  Widget build(BuildContext context) {
    return Listener(
      behavior: HitTestBehavior.opaque,
      onPointerDown: (event) => _start = event.position,
      onPointerUp: (event) {
        final start = _start;
        _start = null;
        if (start == null) return;
        final delta = event.position - start;
        if (delta.dx.abs() < 60 || delta.dx.abs() < delta.dy.abs()) return;
        widget.onSwipe(delta.dx < 0 ? 1 : -1);
      },
      onPointerCancel: (_) => _start = null,
      child: const SizedBox.expand(),
    );
  }
}
