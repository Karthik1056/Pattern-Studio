import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pattern_studio/main.dart';
import 'package:pattern_studio/paste.dart';
import 'package:pattern_studio/store.dart';

class SnapshotStorage implements PracticeStorage {
  final rows = <String, Record>{};
  final commits = <List<Record>>[];
  @override
  Future<List<Record>> readAll() async => rows.values.toList();
  @override
  Future<void> commit(List<Record> changes) async {
    commits.add(changes);
    for (final row in changes) {
      final key = '${row['bucket']}:${row['id']}';
      if (row['data'] == null) {
        rows.remove(key);
      } else {
        rows[key] = jsonDecode(jsonEncode(row)) as Record;
      }
    }
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
    'startup skips unchanged catalogue writes and saves changed seed rows',
    () async {
      final storage = SnapshotStorage();
      await Store.load(storage: storage);
      storage.commits.clear();
      final store = await Store.load(storage: storage);
      expect(store.subpatterns.length, 649);
      expect(storage.commits, isEmpty);
      final key = storage.rows.keys.firstWhere(
        (key) => key.startsWith('taxonomy:'),
      );
      final row = storage.rows[key]!;
      row['data'] = {...row['data'] as Record, 'definition': 'stale seed text'};
      await Store.load(storage: storage);
      expect(storage.commits.single.length, 1);
      expect(storage.commits.single.single['id'], row['id']);
    },
  );
  testWidgets(
    'app stays light with old dark preferences and has no theme selector',
    (tester) async {
      final seed =
          jsonDecode(File('assets/taxonomy.json').readAsStringSync()) as Record;
      final store = Store(seed, persist: (_) async {});
      await store.commit([
        for (final node in (seed['nodes'] as List).cast<Record>())
          store.row('taxonomy', node['id'] as String, node),
      ]);
      await store.setPreferences({'theme': 'dark'});
      await tester.pumpWidget(PatternStudioApp(testStore: store));
      await tester.pumpAndSettle();
      expect(
        tester.widget<MaterialApp>(find.byType(MaterialApp)).themeMode,
        ThemeMode.light,
      );
      expect(find.text('Theme'), findsNothing);
      await tester.pumpWidget(const SizedBox());
    },
  );
}
