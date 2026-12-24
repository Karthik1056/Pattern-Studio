import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pattern_studio/coverage.dart';
import 'package:pattern_studio/logger.dart';
import 'package:pattern_studio/main.dart';
import 'package:pattern_studio/paste.dart';
import 'package:pattern_studio/store.dart';
import 'package:pattern_studio/studio.dart';

Future<Store> seededStore() async {
  final seed =
      jsonDecode(File('assets/taxonomy.json').readAsStringSync()) as Record;
  final store = Store(seed, persist: (_) async {});
  await store.commit([
    for (final row in (seed['nodes'] as List).cast<Record>())
      store.row('taxonomy', row['id'] as String, row),
  ]);
  return store;
}

void main() {
  test('common subset-sum searches find the intended variants', () async {
    final store = await seededStore();
    for (final (query, id) in const [
      ('sum of subset', 'DP.KN.2'),
      ('sum of subsets', 'DP.KN.2'),
      ('sum of subsets backtracking', 'SRC.BT.3'),
      ('generate all subset sums', 'SRC.BT.1'),
    ]) {
      expect(store.search(query).map((node) => node['id']), contains(id));
    }
  });

  testWidgets(
    'Logger restores and reviews a historical draft one attempt at a time',
    (tester) async {
      final store = await seededStore();
      var finished = 0;
      Widget page() => MaterialApp(
        home: Scaffold(
          body: Logger(store: store, onSaved: () => finished++),
        ),
      );
      const first = 'TITLE: First historical attempt\nSUBPATTERN: ARR.SW.9\n';
      const second =
          'TITLE: Second historical attempt\nSUBPATTERN: ARR.SW.9\nDATE: 2026-12-01';
      const raw = '${first}=====\n$second';
      await tester.pumpWidget(page());
      await tester.enterText(find.byType(TextField), raw);
      await tester.pump(const Duration(milliseconds: 300));
      expect(store.get('logger_drafts', 'free')?['raw'], raw);
      await tester.pumpWidget(const SizedBox());
      await tester.pumpAndSettle();
      await tester.pumpWidget(page());
      expect(find.text(raw), findsOneWidget);
      final review = find.text('Review historical attempts');
      await tester.ensureVisible(review);
      await tester.tap(review);
      await tester.pumpAndSettle();
      for (var index = 1; index <= 2; index++) {
        expect(find.text('Attempt $index of 2'), findsOneWidget);
        final save = find.text('Save attempt');
        final list = find
            .descendant(
              of: find.byType(Form),
              matching: find.byType(Scrollable),
            )
            .first;
        await tester.scrollUntilVisible(save, 320, scrollable: list);
        await tester.tap(save);
        await tester.pumpAndSettle();
      }
      expect(store.entries('attempts').map((row) => row['raw_paste']), [
        first,
        second,
      ]);
      expect(store.entries('jobs').single['imported'], 2);
      expect(store.entries('attempts').last['local_day'], '2026-12-01');
      expect(store.get('logger_drafts', 'free'), isNull);
      expect(finished, 1);
      await tester.pumpWidget(const SizedBox());
    },
  );

  test('pasted labels stay in the local inbox until reviewed', () async {
    final store = await seededStore();
    await store.saveAttempt(
      {'id': 'p', 'title': 'Review'},
      {
        'id': 'a',
        'problem_id': 'p',
        'subpattern_id': 'ARR.SW.9',
        'secondary': <String>[],
        'result': 'solved',
        'created_at': '2026-12-17T00:00:00Z',
      },
      unmatchedLabel: 'User phrase',
    );
    final coverage = Coverage(store);
    final gap = coverage.inbox.singleWhere((item) => item['source'] == 'paste');
    expect(gap['label'], 'User phrase');
    await coverage.resolve(gap, node: 'ARR.SW.9');
    final copy = await seededStore();
    await copy.restore(store.exportJson());
    expect(
      Coverage(copy).inbox.any((item) => item['source'] == 'paste'),
      isFalse,
    );
    expect(
      copy.get('coverage_decisions', 'paste:user phrase')?['node_id'],
      'ARR.SW.9',
    );
  });

  test(
    'sheet seed updates add mappings without overwriting a moved problem',
    () async {
      final store = await seededStore();
      final item = <String, dynamic>{
        'title': 'Sliding Window Maximum',
        'source': 'leetcode',
        'source_id': '239',
        'section': 'Sliding Window',
      };
      Record sheet(List<String> labels) => {
        'id': 'test-sheet',
        'name': 'Test Sheet',
        'items': [
          {...item, 'pattern_ids': labels},
        ],
      };
      await store.seedSheets([sheet([])]);
      final id = store.entries('sheet_items').single['id'] as String;
      await store.updateSheetItem(id, 'My section', 'My topic', 7);
      await store.seedSheets([
        sheet(['ARR.SW.6']),
      ]);
      await store.seedSheets([
        sheet(['ARR.SW.6']),
      ]);
      final saved = store.entries('sheet_items').single;
      expect(saved['section'], 'My section');
      expect(saved['order'], 7);
      expect(saved['pattern_ids'], ['ARR.SW.6']);
      await store.updateSheetPatterns(id, ['ARR.MS.6']);
      await store.seedSheets([
        sheet(['ARR.SW.6', 'ARR.SW.1']),
      ]);
      expect(store.entries('sheet_items').single['pattern_ids'], ['ARR.MS.6']);
      final copy = await seededStore();
      await copy.seedSheets([
        sheet(['ARR.SW.6', 'ARR.SW.1']),
      ]);
      await copy.restore(store.exportJson());
      expect(copy.entries('sheet_items').single['section'], 'My section');
      expect(copy.entries('sheet_items').single['pattern_ids'], ['ARR.MS.6']);
    },
  );

  test('backup restores preferences and attempts export quotes text', () async {
    final store = await seededStore();
    await store.setPreferences({'theme': 'dark', 'language': 'python'});
    final problem = {'id': 'p', 'title': 'Prefix, sums'};
    await store.saveAttempt(problem, {
      'id': 'a',
      'problem_id': 'p',
      'subpattern_id': 'ARR.SW.9',
      'secondary': <String>[],
      'result': 'solved',
      'created_at': '2026-12-17T00:00:00Z',
      'notes': 'Line 1\n"Line 2"',
      'raw_paste': 'Original',
    });
    final copy = await seededStore();
    await copy.restore(store.exportJson());
    expect(copy.preferences['theme'], 'dark');
    expect(copy.preferences['language'], 'python');
    expect(copy.exportAttemptsCsv(), contains('"Prefix, sums"'));
    expect(copy.exportAttemptsCsv(), contains('"Line 1\n""Line 2"""'));
  });

  test(
    'historical blocks preserve exact text and ignore delimiters inside code',
    () {
      const first = 'TITLE: A\r\nCODE:\r\n```\r\n=====\r\n```\r\n';
      const second = 'TITLE: B\nNOTES:\n final';
      expect(splitBulk('${first}=====\n$second'), [first, second]);
    },
  );

  test(
    'daily readiness requires core tiers, a trap, and three distinct verified examples',
    () async {
      final store = await seededStore();
      final node = store.get('taxonomy', 'ARR.SW.9')!;
      expect(eligibleForPatternOfDay(node), isTrue);
      expect(eligibleForPatternOfDay({...node, 'tier': 4}), isFalse);
      expect(eligibleForPatternOfDay({...node, 'track': 'optional'}), isFalse);
      expect(
        eligibleForPatternOfDay({
          ...node,
          'traps': [' '],
        }),
        isFalse,
      );
      final examples = node['canonical'] as List;
      expect(
        eligibleForPatternOfDay({
          ...node,
          'canonical': List.filled(3, examples.first),
        }),
        isFalse,
      );
      expect(
        eligibleForPatternOfDay({
          ...node,
          'canonical': [
            ...examples.take(2),
            {...examples[2] as Record, 'verified': false},
          ],
        }),
        isFalse,
      );
    },
  );

  test(
    'an imported ladder reuses stable problem IDs and round-trips a backup',
    () async {
      final store = await seededStore();
      final batch = newId();
      final problems = [
        for (var i = 1; i <= 10; i++)
          {'slot_index': i, 'title': 'Practice $i', 'statement': 'Example $i'},
      ];
      await store.importBatch(batch, 'ARR.SW.9', problems, 'test', 'source');
      await store.importBatch(batch, 'ARR.SW.9', problems, 'test', 'source');
      expect(store.entries('problems'), hasLength(10));
      final problem = store.get('problems', '$batch:1')!;
      final raw = 'TITLE: Practice 1\r\nCODE:\r\nhello';
      final attempt = <String, dynamic>{
        'id': newId(),
        'problem_id': problem['id'],
        'subpattern_id': 'ARR.SW.9',
        'secondary': <String>[],
        'result': 'solved',
        'hints': 0,
        'confidence': 4,
        'created_at': '2026-12-17T00:00:00Z',
        'raw_paste': raw,
        'code': 'hello',
      };
      await store.saveAttempt(problem, attempt);
      await store.saveAttempt(problem, attempt);
      expect(store.history(problem['id'] as String), hasLength(1));
      expect(store.status('ARR.SW.9'), 'Practicing');
      final copy = await seededStore();
      await copy.restore(store.exportJson());
      await copy.restore(store.exportJson());
      expect(copy.exportJson(), store.exportJson());
      expect(copy.get('attempts', attempt['id'] as String)!['raw_paste'], raw);
      expect(copy.exportMarkdown(), contains('hello'));
      await expectLater(
        store.saveAttempt(problem, {
          ...attempt,
          'id': newId(),
          'subpattern_id': 'MADE.UP.1',
        }),
        throwsFormatException,
      );
    },
  );

  test('invalid generation batches fail before importing', () async {
    expect(() => decodeBatch({'problems': []}), throwsFormatException);
    expect(
      () => decodeBatch({
        'problems': [
          {'slot_index': 1, 'title': 'A', 'statement': 'Example'},
          {'slot_index': 1, 'title': 'B', 'statement': 'Example'},
        ],
      }),
      throwsFormatException,
    );
  });

  testWidgets(
    'the library opens Sliding Window and the multi-constraint studio',
    (tester) async {
      await tester.pumpWidget(PatternStudioApp(testStore: await seededStore()));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Library'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byType(TextField).first,
        'Multi-constraint window',
      );
      await tester.pumpAndSettle();
      final row = find.widgetWithText(ListTile, 'Multi-constraint window');
      await tester.ensureVisible(row);
      tester.widget<ListTile>(row).onTap!();
      await tester.pumpAndSettle();
      expect(find.text('Generate 10'), findsOneWidget);
      expect(find.text('Copy prompt'), findsOneWidget);
      expect(find.text('Practice ladder'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    },
  );
}
