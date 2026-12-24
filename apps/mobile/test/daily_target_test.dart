import 'dart:math';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pattern_studio/daily.dart';
import 'package:pattern_studio/paste.dart';
import 'package:pattern_studio/practice_pages.dart';
import 'package:pattern_studio/sheet_data.dart';
import 'package:pattern_studio/studio.dart';
import 'phase_one_test.dart' show seededStore;

void main() {
  test(
    'bundled Striver A2Z seeds all 448 problems and skips duplicate CSV memberships',
    () async {
      final store = await seededStore();
      // Simulate an existing DB that previously had an empty striver-a2z sheet row.
      await store.commit([
        store.row('sheets', 'striver-a2z', {
          'id': 'striver-a2z',
          'name': 'Striver A2Z',
          'bundled': true,
        }),
      ]);
      await store.seedSheets(
        (jsonDecode(File('assets/sheets.json').readAsStringSync()) as List)
            .cast<Record>(),
      );
      expect(
        store
            .entries('sheet_items')
            .where((item) => item['sheet_id'] == 'striver-a2z'),
        hasLength(448),
      );
      final csv = File(
        '../../docs/examples/striver-upload-example.csv',
      ).readAsStringSync();
      expect(await store.importSheetFile(csv), 0);
      expect(
        store
            .entries('sheet_items')
            .where((item) => item['sheet_id'] == 'striver-a2z'),
        hasLength(448),
      );
    },
  );
  test(
    'daily pattern has one linked canonical problem without a generated batch',
    () async {
      final store = await seededStore();
      final practice = DailyPractice(
        store,
        clock: () => DateTime(2026, 12, 22, 12),
        random: Random(3),
      );
      final card = await practice.openCard();
      final a = practice.item(card, 'A');
      expect(a['problem_id'], isA<String>());
      final problem = store.get('problems', a['problem_id'] as String)!;
      final node = store.nodes.firstWhere((n) => n['id'] == a['node_id']);
      expect(
        (node['canonical'] as List).cast<Record>().any(
          (r) => problemKeys(r).any(problemKeys(problem).contains),
        ),
        isTrue,
      );
      expect(store.entries('batches'), isEmpty);
      final started = await practice.start(practice.today, 'A');
      expect(practice.item(started, 'A')['problem_id'], a['problem_id']);
    },
  );
  test(
    'copied generation prompt includes exact target and its linked references',
    () async {
      final store = await seededStore();
      final node = store.subpatterns.firstWhere(
        (n) => (n['canonical'] as List).any(
          (r) => r['source'] == 'leetcode' && r['verified'] == true,
        ),
      );
      final prompt = store.generationPrompt(
        node['id'] as String,
        'example-batch',
      );
      expect(prompt, contains(node['id']));
      expect(prompt, contains(node['name']));
      expect(prompt, contains('https://leetcode.com/problems/'));
      expect(
        prompt,
        contains('exact subpattern as their intended primary approach'),
      );
      expect(prompt, contains('three distinct checked input/output examples'));
      expect(
        prompt,
        isNot(contains('one trap that calls for a different approach')),
      );
    },
  );
  testWidgets(
    'today opens one selected generated problem without opening the ten-slot studio',
    (tester) async {
      final store = await seededStore();
      final practice = DailyPractice(
        store,
        clock: () => DateTime(2026, 12, 22, 12),
        random: Random(3),
      );
      final card = await practice.openCard();
      final node = practice.item(card, 'A')['node_id'] as String;
      await store.importBatch(
        'daily-target-batch',
        node,
        [
          for (var i = 1; i <= 10; i++)
            {
              'slot_index': i,
              'title': 'Daily generated $i',
              'statement': 'A complete original problem statement.',
            },
        ],
        'paste',
        'pasted ten problems',
      );
      await store.commit([
        store.row('daily_cards', practice.today, {
          ...card,
          'items': {
            ...card['items'] as Record,
            'A': {...practice.item(card, 'A'), 'problem_id': null},
          },
        }),
      ]);
      await practice.openCard();
      expect(
        practice.item(practice.card(practice.today)!, 'A')['problem_id'],
        'daily-target-batch:1',
      );
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: TodayPage(
              practice: practice,
              generation: GenerationConfig(),
              onLog: () {},
              onSheets: () {},
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Daily generated 1'), findsOneWidget);
      expect(find.textContaining('Pattern:'), findsOneWidget);
      expect(find.textContaining('Subpattern:'), findsOneWidget);
      expect(find.text('Daily generated 2'), findsNothing);
      final button = find.text("Open today's problem");
      await tester.ensureVisible(button);
      await tester.pumpAndSettle();
      await tester.tap(button);
      await tester.pumpAndSettle();
      expect(find.byType(ProblemPage), findsOneWidget);
      expect(find.byType(Studio), findsNothing);
      await tester.pumpWidget(const SizedBox());
    },
  );
}
