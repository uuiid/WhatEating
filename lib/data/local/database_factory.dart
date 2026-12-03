import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import 'app_database.dart';

void _setup(dynamic rawDb) => rawDb.execute('PRAGMA foreign_keys = ON');

QueryExecutor openAppQuery() => LazyDatabase(() async {
  final dir = await getApplicationSupportDirectory();
  if (!dir.existsSync()) dir.createSync(recursive: true);
  final file = p.join(dir.path, 'what_eating.sqlite');
  return NativeDatabase.createInBackground(File(file), setup: _setup);
});

AppDatabase openInMemoryDatabase() =>
    AppDatabase(NativeDatabase.memory(setup: _setup));
