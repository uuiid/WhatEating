import 'package:flutter_riverpod/flutter_riverpod.dart';

DateTime mondayOf(DateTime date) {
  final day = DateTime(date.year, date.month, date.day);
  return day.subtract(Duration(days: day.weekday - 1));
}

class WeekStart extends Notifier<DateTime> {
  @override
  DateTime build() => mondayOf(DateTime.now());

  void shift(int weeks) {
    final base = state;
    state = DateTime(base.year, base.month, base.day + weeks * 7);
  }

  void jumpTo(DateTime date) => state = mondayOf(date);
}

final weekStartProvider = NotifierProvider<WeekStart, DateTime>(WeekStart.new);

final weekDaysProvider = Provider<List<DateTime>>((ref) {
  final monday = ref.watch(weekStartProvider);
  return List<DateTime>.generate(
    7,
    (i) => DateTime(monday.year, monday.month, monday.day + i),
  );
});
