import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import 'app_database.dart';

QueryExecutor openAppQuery() {
  return LazyDatabase(() async {
    final dir = await getApplicationDocumentsDirectory();
    final file = p.join(dir.path, 'what_eating.sqlite');
    return NativeDatabase.createInBackground(
      File(file),
      setup: (rawDb) {
        rawDb.execute('PRAGMA foreign_keys = ON');
      },
    );
  });
}

AppDatabase openInMemoryDatabase() => AppDatabase(
  NativeDatabase.memory(
    setup: (rawDb) {
      rawDb.execute('PRAGMA foreign_keys = ON');
    },
  ),
);
