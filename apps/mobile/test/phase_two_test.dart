import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pattern_studio/daily.dart';
import 'package:pattern_studio/main.dart';
import 'package:pattern_studio/paste.dart';
import 'package:pattern_studio/practice_pages.dart';
import 'package:pattern_studio/practice_selection.dart';

import 'phase_one_test.dart' show seededStore;

const window = 'ARR.SW.9';
const windowOther = 'ARR.SW.8';
const prefix = 'ARR.PS.2';

Record exercise(String id) => {
  'id': id,
  'title': 'Exercise $id',
  'statement': 'Find the smallest valid period for $id.',
};

Record attempt(
  String id,
  Record problem,
  String node,
  DateTime time, {
  int confidence = 4,
  String result = 'solved',
}) => {
  'id': id,
  'problem_id': problem['id'],
  'subpattern_id': node,
  'secondary': <String>[],
  'created_at': time.toUtc().toIso8601String(),
  'local_day': localDay(time),
  'result': result,
  'hints': 0,
  'confidence': confidence,
  'code': 'previous_private_code',
  'notes': 'previous_private_notes',
};

List<Record> bundledSheets() =>
    (jsonDecode(File('assets/sheets.json').readAsStringSync()) as List)
        .cast<Record>();

void main() {
  test(
    'Old friends excludes recent reveals and due reviews double the weight',
    () {
      final now = DateTime(2026, 12, 20);
      final problem = exercise('old');
      final index = PracticeHistory(
        [problem],
        [
          attempt(
            'first',
            problem,
            window,
            now.subtract(const Duration(days: 45)),
          ),
        ],
      );
      ({List<SurprisePick> candidates, bool relaxed}) pool({
        Set<String> due = const {},
        List<Record> events = const [],
      }) => surprisePool(
        problems: [problem],
        history: index,
        events: events,
        today: localDay(now),
        mode: SurpriseMode.oldFriends,
        cooldown: 14,
        due: due,
      );
      expect(
        pool(due: {'old'}).candidates.single.weight,
        pool().candidates.single.weight * 2,
      );
      expect(
        pool(
          events: [
            {
              'problem_id': 'other',
              'node_id': prefix,
              'day': '2026-12-19',
              'shown_at': '2026-12-19T08:00:00Z',
            },
            {
              'problem_id': 'old',
              'node_id': window,
              'day': '2026-12-01',
              'shown_at': '2026-12-01T08:00:00Z',
            },
          ],
        ).candidates,
        isEmpty,
      );
    },
  );

  test(
    'bundled sheets seed once and shared solves survive a fresh backup restore',
    () async {
      final store = await seededStore();
      await store.seedSheets(bundledSheets());
      await store.seedSheets(bundledSheets());
      final practice = DailyPractice(store);
      expect(practice.sheetItems('neetcode150'), hasLength(150));
      expect(practice.sheetItems('blind75'), hasLength(75));
      expect(practice.sheetItems('cses'), hasLength(400));
      expect(practice.sheetItems('striver-a2z'), hasLength(448));
      expect(store.get('sheets', 'striver-a2z')?['sections'], hasLength(20));
      expect(store.entries('problems'), hasLength(898));
      const import =
          'sheet,section,subsection,order,title,source,source_id,pattern_ids\n'
          'My Review,Base,"Pair, lookup",1,Two Sum,LeetCode,LC:0001,ARR.AH.3\n';
      expect(await store.importSheetFile(import), 1);
      expect(await store.importSheetFile(import), 0);
      final item = practice.sheetItems('custom:my review').single;
      expect(item['subsection'], 'Pair, lookup');
      expect(practice.sheetPattern(item), 'ARR.AH.3');
      final problem = store.get('problems', item['problem_id'] as String)!;
      await store.saveAttempt({
        ...problem,
        'statement': 'A statement pasted by the learner.',
      }, attempt('sum', problem, 'ARR.AH.3', DateTime(2026, 12, 14)));
      final sameId = item['problem_id'];
      for (final sheet in ['neetcode150', 'blind75', 'custom:my review']) {
        final overlap = practice
            .sheetItems(sheet)
            .singleWhere((i) => i['problem_id'] == sameId);
        expect(
          practice.history.isSolved(
            store.get('problems', overlap['problem_id'] as String)!,
          ),
          isTrue,
        );
      }
      final copy = await seededStore();
      await copy.seedSheets(bundledSheets());
      final seededItem = practice
          .sheetItems('neetcode150')
          .singleWhere((i) => i['problem_id'] == sameId);
      await store.updateSheetItem(
        seededItem['id'] as String,
        'My order',
        'Pairs',
        2,
      );
      await copy.restore(store.exportJson());
      await copy.restore(store.exportJson());
      expect(
        copy.get('sheet_items', seededItem['id'] as String)?['section'],
        'My order',
      );
      expect(
        copy.get('problems', sameId as String)?['statement'],
        'A statement pasted by the learner.',
      );
      expect(copy.get('attempts', 'sum'), isNotNull);
      await expectLater(
        store.importSheetFile('title,pattern_ids\nX,UNKNOWN.X'),
        throwsFormatException,
      );
      expect(store.entries('jobs').last['failed'], 1);
      expect(practice.sheetItems('custom:imported sheet'), isEmpty);
    },
  );

  test(
    'legacy solves with a platform identity count on imported sheets',
    () async {
      final store = await seededStore();
      final problem = {
        ...exercise('legacy-uuid'),
        'source': 'leetcode',
        'source_id': 'leetcode:0001',
      };
      await store.saveAttempt(
        problem,
        attempt('legacy', problem, 'ARR.AH.3', DateTime(2026, 12, 14)),
      );
      await store.seedSheets(bundledSheets());
      final twoSum = store
          .entries('problems')
          .singleWhere((p) => p['title'] == 'Two Sum');
      expect(DailyPractice(store).history.isSolved(twoSum), isTrue);
    },
  );

  test(
    'one stable card per day, explicit skip and rotation, with grace completion',
    () async {
      final store = await seededStore();
      var now = DateTime(2026, 12, 16, 23, 40);
      final practice = DailyPractice(
        store,
        clock: () => now,
        random: Random(12),
      );
      await store.importSheetFile(
        'title,order\nFirst,1\nSecond,2\nThird,3',
        name: 'Focused',
      );
      await practice.configure({
        'active_sheet': 'custom:focused',
        'goal': 'B',
        'grace': true,
      });
      final first = await practice.openCard();
      expect(await practice.openCard(), first);
      final day = localDay(now);
      final a = practice.item(first, 'A')['node_id'];
      final skip = await practice.skipB(day);
      final original = (skip['skipped_b'] as Record)['problem_id'];
      final replacement = practice.item(skip, 'B')['problem_id'] as String;
      expect(replacement, isNot(original));
      expect(await practice.skipB(day), skip);
      await practice.start(day, 'B');
      final sameB = practice.item(
        await practice.openCard(regenerate: true),
        'B',
      );
      expect(sameB['problem_id'], replacement);
      expect(store.entries('jobs').last['origin'], 'daily_regenerate');
      final lastNode = practice.item(practice.card(day)!, 'A')['node_id'];

      now = DateTime(2026, 12, 17, 1, 10);
      expect(practice.graceCard()?['id'], day);
      final problem = store.get('problems', replacement)!;
      await store.saveAttempt(problem, {
        ...attempt('grace', problem, window, now),
        'daily_day': day,
        'daily_slot': 'B',
      });
      expect(
        practice.completedAttempt(practice.card(day)!, 'B')?['id'],
        'grace',
      );
      expect(practice.streaks().daily, 1);
      final next = await practice.openCard();
      expect(practice.item(next, 'A')['node_id'], isNot(lastNode ?? a));
      expect(practice.item(next, 'B')['problem_id'], original);
      final copy = await seededStore();
      await copy.restore(store.exportJson());
      final restarted = DailyPractice(
        copy,
        clock: () => now,
        random: Random(91),
      );
      expect(await restarted.openCard(), next);
      expect(restarted.streaks(), practice.streaks());
    },
  );

  test(
    'weekly freeze bridges a missed day while Surprise has a separate streak',
    () {
      final days = {'2026-12-14': true, '2026-12-16': true};
      expect(
        derivedStreak(today: '2026-12-16', complete: days, freezesPerWeek: 1),
        3,
      );
      expect(
        derivedStreak(today: '2026-12-16', complete: days, freezesPerWeek: 0),
        1,
      );
      expect(
        derivedStreak(today: '2026-12-19', complete: days, freezesPerWeek: 1),
        0,
      );
    },
  );

  test('Surprise modes, seeded weights, short history and cooldown', () {
    final now = DateTime(2026, 12, 20);
    final today = localDay(now);
    final problems = [for (var i = 0; i < 10; i++) exercise('$i')];
    final attempts = [
      for (final (i, p) in problems.indexed)
        attempt(
          'a$i',
          p,
          i == 0
              ? prefix
              : i == 8
              ? windowOther
              : window,
          now.subtract(Duration(days: i == 9 ? 2 : 10 + i * 3)),
          confidence: i == 7 ? 2 : 4,
        ),
      attempt(
        'failure',
        problems[6],
        window,
        now.subtract(const Duration(days: 10)),
        result: 'abandoned',
      ),
    ];
    final index = PracticeHistory(problems, attempts);
    final events = [
      {
        'problem_id': '0',
        'node_id': prefix,
        'day': '2026-12-19',
        'shown_at': '2026-12-19T07:00:00Z',
      },
      {
        'problem_id': '2',
        'node_id': window,
        'day': '2026-12-18',
        'shown_at': '2026-12-18T07:00:00Z',
      },
    ];
    final cases = [
      for (final mode in SurpriseMode.values)
        surprisePool(
          problems: problems,
          history: index,
          events: events,
          today: today,
          mode: mode,
          focus: window,
          cooldown: 14,
        ),
    ];
    Set<String> ids(int mode) =>
        cases[mode].candidates.map((r) => r.problem).toSet();
    expect(ids(0), {'1', '3', '4', '5', '6', '7', '8'});
    expect(ids(1), {'1', '3', '4', '5', '6', '7'});
    expect(ids(2), {'6', '7'});
    expect(ids(3), {'7', '8'});
    expect(ids(4), ids(0));
    final choices = cases.first.candidates
        .map((p) => (p.problem, p.weight))
        .toList();
    expect(
      weightedPick(choices, Random(18)),
      weightedPick(choices, Random(18)),
    );
    final small = surprisePool(
      problems: problems.take(3),
      history: index,
      events: events,
      today: today,
      mode: SurpriseMode.any,
      cooldown: 14,
    );
    expect(small.relaxed, isTrue);
    expect(small.candidates.map((p) => p.problem), ['1', '2']);
  });

  test(
    'Surprise reveal excludes the solution, pattern and guess until submission',
    () async {
      final store = await seededStore();
      final now = DateTime(2026, 12, 20, 10);
      final practice = DailyPractice(
        store,
        clock: () => now,
        random: Random(10),
      );
      final problem = {
        ...exercise('secret'),
        'target_subpattern_id': window,
        'url': 'https://example.com/topic-clue/',
      };
      await store.saveAttempt(
        problem,
        attempt(
          'prior',
          problem,
          window,
          now.subtract(const Duration(days: 31)),
        ),
      );
      final day = (await practice.openCard())['id'] as String;
      final reveal = (await practice.openSurprise(day, SurpriseMode.hard))!;
      expect(
        (await practice.openSurprise(day, SurpriseMode.any))!.id,
        reveal.id,
      );
      expect(await practice.hint(reveal.id), isNull);
      await practice.guess(reveal.id, window);
      await practice.guess(reveal.id, prefix);
      final payload = jsonEncode(practice.reveal(reveal.id)!.toJson());
      for (final value in [
        window,
        'previous_private_code',
        'previous_private_notes',
        'topic-clue',
        'target_subpattern_id',
      ]) {
        expect(payload, isNot(contains(value)));
      }
      expect(practice.comparison(reveal.id), isNull);
      final context = practice.surpriseLog(reveal.id);
      expect(context.log.guess, window);
      expect(context.log.hintLevel, 0);
      await store.saveAttempt(context.problem, {
        ...attempt('resurfaced', problem, window, now),
        'daily_day': day,
        'daily_slot': 'C',
        'surprise_id': reveal.id,
      });
      expect(practice.comparison(reveal.id)?.prior?['id'], 'prior');
      expect(practice.streaks().surprise, 1);
      final copy = await seededStore();
      await copy.restore(store.exportJson());
      final restarted = DailyPractice(copy, clock: () => now);
      expect(restarted.comparison(reveal.id)?.attempt['id'], 'resurfaced');
    },
  );

  test(
    'recognition drill keeps three distinct choices and persists the first answer',
    () async {
      final store = await seededStore();
      var now = DateTime(2026, 12, 20, 10);
      final practice = DailyPractice(
        store,
        clock: () => now,
        random: Random(10),
      );
      await practice.configure({'focus_node': window});
      for (final (i, node) in [window, prefix, prefix].indexed) {
        final problem = exercise('$i');
        await store.saveAttempt(problem, attempt('a$i', problem, node, now));
      }
      final selected = await practice.openCard();
      final drill = (await practice.openDrill(selected['id'] as String))!;
      expect(drill['choices'], hasLength(3));
      final answer = drill['answer'] as int;
      now = now.add(const Duration(seconds: 13));
      final submitted = await practice.answerDrill(
        drill['id'] as String,
        answer,
        {},
      );
      expect(submitted['correct'], isTrue);
      expect(submitted['seconds'], 13);
      expect(
        await practice.answerDrill(drill['id'] as String, (answer + 1) % 3, {}),
        submitted,
      );
    },
  );

  testWidgets('Today shows three slots and Sheets opens an imported problem', (
    tester,
  ) async {
    final store = await seededStore();
    await store.importSheetFile(
      'title,section\nLocal Exercise,Warmup',
      name: 'Local sheet',
    );
    await tester.pumpWidget(PatternStudioApp(testStore: store));
    await tester.pumpAndSettle();
    expect(find.text('Pattern of the Day'), findsOneWidget);
    expect(find.text('DSA Problem of the Day'), findsOneWidget);
    await tester.tap(find.text('Sheets'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Local sheet'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Warmup'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Local Exercise'));
    await tester.pumpAndSettle();
    expect(find.text('Log solution'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets(
    'Surprise screen hides prior code and the saved pattern during the cold solve',
    (tester) async {
      final store = await seededStore();
      final now = DateTime(2026, 12, 20, 10);
      final practice = DailyPractice(
        store,
        clock: () => now,
        random: Random(10),
      );
      final p = exercise('cold');
      await store.saveAttempt(
        p,
        attempt('prior', p, window, now.subtract(const Duration(days: 10))),
      );
      final day = (await practice.openCard())['id'] as String;
      final reveal = (await practice.openSurprise(day, SurpriseMode.hard))!;
      await tester.pumpWidget(
        MaterialApp(
          home: SurprisePage(practice: practice, encounterId: reveal.id),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text(practice.nodeName(window)), findsNothing);
      expect(find.text('previous_private_code'), findsNothing);
      expect(find.text('Reveal pattern hint'), findsNothing);
      await tester.ensureVisible(find.text('I’m not sure'));
      await tester.tap(find.text('I’m not sure'));
      await tester.pumpAndSettle();
      expect(find.text('Guess recorded.'), findsOneWidget);
      expect(find.text(practice.nodeName(window)), findsNothing);
      await tester.ensureVisible(find.text('Submit solution'));
      await tester.tap(find.text('Submit solution'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byType(TextField).first,
        'TITLE: Surprise problem\nRESULT: solved\nCODE:\nnew_code',
      );
      await tester.ensureVisible(find.text('Review and save'));
      await tester.tap(find.text('Review and save'));
      await tester.pumpAndSettle();
      expect(find.text(practice.nodeName(window)), findsNothing);
      expect(find.text('previous_private_code'), findsNothing);
      await tester.scrollUntilVisible(
        find.text('Save attempt'),
        350,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(find.text('Save attempt'));
      await tester.pumpAndSettle();
      expect(practice.comparison(reveal.id)?.attempt['code'], 'new_code');
      expect(
        practice.comparison(reveal.id)?.attempt['recognition_mode'],
        'resurface',
      );
      expect(find.text(practice.nodeName(window)), findsOneWidget);
      expect(find.text('previous_private_code'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    },
  );
}
