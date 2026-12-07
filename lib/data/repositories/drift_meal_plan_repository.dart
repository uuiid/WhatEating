import 'package:drift/drift.dart';

import '../../domain/entities/meal.dart';

import '../../domain/repositories/meal_plan_repository.dart';
import '../local/app_database.dart' as db;

int dayKey(DateTime date) =>
    DateTime(date.year, date.month, date.day).millisecondsSinceEpoch;

MealEntry _toEntity(db.MealEntry row) => MealEntry(
  id: row.id,
  date: DateTime.fromMillisecondsSinceEpoch(row.date),
  mealType: MealType.values.firstWhere((t) => t.order == row.mealType),
  dishId: row.dishId,
  note: row.note,
);

class DriftMealPlanRepository implements MealPlanRepository {
  DriftMealPlanRepository(this._db);

  final db.AppDatabase _db;

  @override
  Future<DailyMealPlan> getPlan(DateTime date) async {
    final key = dayKey(date);
    final rows = await (_db.select(
      _db.mealEntries,
    )..where((t) => t.date.equals(key))).get();
    final entries = rows.map(_toEntity).toList()
      ..sort((a, b) => a.mealType.order.compareTo(b.mealType.order));
    return DailyMealPlan(
      date: DateTime.fromMillisecondsSinceEpoch(key),
      entries: entries,
    );
  }

  @override
  Future<List<DailyMealPlan>> getPlans(DateTime start, DateTime end) async {
    final startKey = dayKey(start);
    final endKey = dayKey(end);
    final rows =
        await (_db.select(_db.mealEntries)..where(
              (t) =>
                  t.date.isBiggerOrEqualValue(startKey) &
                  t.date.isSmallerOrEqualValue(endKey),
            ))
            .get();

    final byDay = <int, List<MealEntry>>{};
    for (final row in rows) {
      byDay.putIfAbsent(row.date, () => []).add(_toEntity(row));
    }

    final plans = <DailyMealPlan>[];
    var cursor = DateTime.fromMillisecondsSinceEpoch(startKey);
    final last = DateTime.fromMillisecondsSinceEpoch(endKey);
    while (!cursor.isAfter(last)) {
      final entries = List<MealEntry>.of(
        byDay[dayKey(cursor)] ?? const <MealEntry>[],
      )..sort((a, b) => a.mealType.order.compareTo(b.mealType.order));
      plans.add(DailyMealPlan(date: cursor, entries: entries));
      cursor = DateTime(cursor.year, cursor.month, cursor.day + 1);
    }
    return plans;
  }

  @override
  Future<void> upsertEntry(MealEntry entry) => _db.transaction(() async {
    final key = dayKey(entry.date);
    final slot =
        _db.mealEntries.date.equals(key) &
        _db.mealEntries.mealType.equals(entry.mealType.order) &
        _db.mealEntries.id.equals(entry.id).not();
    await (_db.delete(_db.mealEntries)..where((t) => slot)).go();
    await _db
        .into(_db.mealEntries)
        .insertOnConflictUpdate(
          db.MealEntriesCompanion.insert(
            id: entry.id,
            date: key,
            mealType: entry.mealType.order,
            dishId: entry.dishId,
            note: Value(entry.note),
          ),
        );
  });

  @override
  Future<void> removeEntry(String entryId) async {
    await (_db.delete(
      _db.mealEntries,
    )..where((t) => t.id.equals(entryId))).go();
  }

  @override
  Future<void> moveEntry(String entryId, DateTime newDate, MealType newType) =>
      _db.transaction(() async {
        final key = dayKey(newDate);
        final slot =
            _db.mealEntries.date.equals(key) &
            _db.mealEntries.mealType.equals(newType.order) &
            _db.mealEntries.id.equals(entryId).not();
        await (_db.delete(_db.mealEntries)..where((t) => slot)).go();
        await (_db.update(
          _db.mealEntries,
        )..where((t) => t.id.equals(entryId))).write(
          db.MealEntriesCompanion(
            date: Value(key),
            mealType: Value(newType.order),
          ),
        );
      });
}
