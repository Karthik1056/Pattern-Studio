import 'dart:convert';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pattern_studio/analytics.dart';
import 'package:pattern_studio/analytics_pages.dart';
import 'package:pattern_studio/blind_practice.dart';
import 'package:pattern_studio/daily.dart';
import 'package:pattern_studio/paste.dart';
import 'package:pattern_studio/report_book.dart';
import 'package:pattern_studio/store.dart';
import 'package:pattern_studio/weekly_report.dart';

import 'phase_one_test.dart' show seededStore;
import 'phase_two_test.dart' show attempt, exercise, prefix, window;

void main() {
  test(
    'Analytics recompute the same metrics from restored raw events',
    () async {
      final store = await seededStore();
      final problem = {
        ...exercise('original-id'),
        'source': 'leetcode',
        'source_id': '135',
        'difficulty': 'medium',
      };
      final alias = {...problem, 'id': 'sheet-id'};
      final second = exercise('second');
      final first = {
        ...attempt('first', problem, window, DateTime(2027, 1, 2)),
        'recognition_seconds': 60,
        'solve_seconds': 600,
        'brute_first': true,
        'context': 'pattern_ladder',
        'mistakes': [
          {'category': 'boundary', 'text': '=tool("value")'},
        ],
      };
      final later = {
        ...attempt(
          'later',
          alias,
          window,
          DateTime(2027, 1, 9),
          result: 'needed_solution',
        ),
        'recognition_seconds': 240,
        'solve_seconds': 1200,
        'brute_first': false,
        'hints': 2,
        'context': 'review',
        'guess_before_hint': true,
        'guessed_node_id': prefix,
        'surprise_id': 'saved-guess',
      };
      await store.saveAttempt(problem, first);
      await store.saveAttempt(alias, later);
      await store.saveAttempt(
        second,
        attempt('second', second, prefix, DateTime(2027, 1, 9)),
      );
      await store.commit([
        store.row('sheets', 'test-sheet', {
          'id': 'test-sheet',
          'name': 'Test Sheet',
        }),
        store.row('sheet_items', 'test-item', {
          'id': 'test-item',
          'sheet_id': 'test-sheet',
          'problem_id': alias['id'],
          'section': 'Array',
          'subsection': 'Window',
          'order': 1,
          'pattern_ids': [window],
        }),
      ]);
      final now = DateTime(2027, 1, 9, 17);
      final practice = DailyPractice(store, clock: () => now);
      await practice.openCard();
      await store.commit([
        store.row('recognition_drills', 'drill', {
          'id': 'drill',
          'day': practice.today,
          'node_id': window,
          'choices': [
            {'node_id': window, 'text': 'A'},
            {'node_id': prefix, 'text': 'B'},
            {'node_id': window, 'text': 'C'},
          ],
          'answer': 0,
          'picked': 1,
          'correct': false,
          'guesses': {'0': window},
          'opened_at': now.toIso8601String(),
        }),
      ]);
      final analytics = ReportBook(store, clock: () => now).analytics();
      expect(analytics.activity.rows.last['attempts'], 2);
      expect(
        analytics.strength.rows.singleWhere(
          (r) => r['node_id'] == window,
        )['strength'],
        greaterThan(0),
      );
      expect(
        analytics.strength.rows.singleWhere(
          (r) => r['node_id'] == 'ARR.SW.1',
        )['strength'],
        isNull,
      );
      expect(analytics.confusion.rows, hasLength(3));
      expect(
        analytics.accuracy.rows.singleWhere(
          (r) => r['node_id'] == window,
        )['rate'],
        0.5,
      );
      expect(analytics.relapse.rows.single['rate'], 1);
      expect(analytics.solveTime.rows.single['median_minutes'], 15);
      expect(
        analytics.habits.rows.singleWhere(
          (r) => r['node_id'] == window,
        )['mean_hints'],
        1,
      );
      expect(
        analytics.recognition.rows
            .where((r) => r['node_id'] == window)
            .map((r) => r['mode']),
        unorderedEquals(['Guided', 'Resurface']),
      );
      expect(analytics.sheets.rows.every((row) => row['solved'] == 1), isTrue);
      expect(analytics.sheets.rows, hasLength(3));
      expect(analytics.mistakes.csv(), contains('"\'=tool(""value"")"'));
      expect(sampleWarning(analytics.relapse.rows.single), 'Based on 1 review');
      expect(analytics.volume.rows.last['new'], 1);

      final restored = await seededStore();
      await restored.restore(store.exportJson());
      final again = ReportBook(restored, clock: () => now).analytics();
      expect(
        {for (final e in again.tables.entries) e.key: e.value.rows},
        {for (final e in analytics.tables.entries) e.key: e.value.rows},
      );
    },
  );

  test(
    'Weekly snapshots preserve the Sunday cutoff and survive edits and backup',
    () async {
      final store = await seededStore();
      final problem = exercise('report-problem');
      final logged = {
        ...attempt(
          'original-report-attempt',
          problem,
          window,
          DateTime(2027, 1, 9, 14),
        ),
        'recognition_seconds': 90,
        'context': 'pattern_ladder',
      };
      await store.saveAttempt(problem, logged);
      await store.saveAttempt(
        exercise('sunday'),
        attempt('sunday', exercise('sunday'), window, DateTime(2027, 1, 10, 7)),
      );
      expect(latestReportSunday(DateTime(2027, 1, 10, 7, 59)), '2027-01-03');
      final now = DateTime(2027, 1, 10, 8);
      expect(latestReportSunday(now), '2027-01-10');
      final book = ReportBook(store, clock: () => now);
      await Future.wait([book.ensureLatest(), book.ensureLatest()]);
      final saved = book.reports.single;
      expect(saved['data']['summary']['problems_solved'], 1);
      expect(saved['data']['recognition'][0]['median_seconds'], 90);
      expect(saved['data']['due_next_week'].single['due_on'], '2027-01-12');
      expect(saved['markdown'], contains('Based on 1 timed attempt'));
      await store.editAttempt({...logged, 'recognition_seconds': 180});
      expect(
        book.recompute('2027-01-10').data['recognition'][0]['median_seconds'],
        180,
      );
      await book.ensureLatest();
      expect(book.reports.single, saved);
      final restored = await seededStore();
      await restored.restore(store.exportJson());
      expect(ReportBook(restored, clock: () => now).reports.single, saved);
    },
  );

  test(
    'Blind recognition locks the first timed guess and excludes seen or repeat problems',
    () async {
      final store = await seededStore();
      final viewed = {...exercise('viewed'), 'difficulty': 'medium'};
      final blindProblem = {...exercise('unseen'), 'difficulty': 'medium'};
      await store.commit([
        store.row('problems', 'viewed', viewed),
        store.row('problems', 'unseen', blindProblem),
      ]);
      await store.recordProblemExposure('viewed');
      var now = DateTime(2027, 1, 5, 14);
      final practice = DailyPractice(
        store,
        clock: () => now,
        random: Random(2),
      );
      final blind = BlindPractice(practice);
      final session = (await blind.open())!;
      expect(session['problem_id'], 'unseen');
      final id = session['id'] as String;
      now = now.add(const Duration(seconds: 119));
      await blind.guess(id, window);
      now = now.add(const Duration(seconds: 8));
      await blind.guess(id, prefix);
      expect(blind.pending!['guess'], window);
      expect(blind.pending!['guess_seconds'], 119);
      final log = {
        ...attempt('blind-solve', blindProblem, window, now),
        'blind_id': id,
        'recognition_mode': 'blind',
        'guess_before_hint': true,
        'recognition_seconds': 119,
        'guessed_node_id': window,
      };
      await store.saveAttempt(blindProblem, log);
      expect(blind.pending, isNull);
      await expectLater(
        store.saveAttempt(blindProblem, {...log, 'id': 'duplicate'}),
        throwsFormatException,
      );
      final book = ReportBook(store, clock: () => now);
      expect(book.analytics().coldRecognition.rows.single['correct'], 1);
      expect(book.analytics().coldRecognition.rows.single['eligible'], 1);
      await store.editAttempt({...log, 'subpattern_id': prefix});
      expect(book.analytics().coldRecognition.rows.single['correct'], 0);
      final restored = await seededStore();
      await restored.restore(store.exportJson());
      expect(
        ReportBook(
          restored,
          clock: () => now,
        ).analytics().coldRecognition.rows.single['eligible'],
        1,
      );
    },
  );

  testWidgets(
    'Analytics shows sample sizes and exports chart CSV and reports',
    (tester) async {
      final store = await seededStore();
      final problem = exercise('chart');
      await store.saveAttempt(problem, {
        ...attempt('chart-attempt', problem, window, DateTime(2027, 1, 9)),
        'surprise_id': 'chart-surprise',
        'guessed_node_id': prefix,
        'recognition_seconds': 70,
        'recognition_mode': 'resurface',
      });
      final now = DateTime(2027, 1, 10, 12);
      final practice = DailyPractice(store, clock: () => now);
      final reports = ReportBook(store, clock: () => now);
      final exports = <Record>[];
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(platform, (MethodCall call) async {
        if (call.method == 'export')
          exports.add(Map<String, dynamic>.from(call.arguments as Map));
        return null;
      });
      addTearDown(() => messenger.setMockMethodCallHandler(platform, null));
      await tester.pumpWidget(
        MaterialApp(
          home: AnalyticsPage(book: reports, practice: practice),
        ),
      );
      expect(find.text('Based on 0 timed attempts'), findsOneWidget);
      await tester.tap(find.text('Activity heatmap'));
      await tester.pumpAndSettle();
      // Long daily list is hidden until a heatmap cell is tapped.
      expect(
        find.text('Tap a day on the heatmap to see its activity.'),
        findsOneWidget,
      );
      expect(find.text('2027-01-09'), findsNothing);
      // Calendar starts on January 2027 and navigates across months and years.
      expect(find.text('January 2027'), findsOneWidget);
      await tester.tap(find.byTooltip('Previous month'));
      await tester.pumpAndSettle();
      expect(find.text('December 2026'), findsOneWidget);
      await tester.tap(find.byTooltip('Next month'));
      await tester.pumpAndSettle();
      expect(find.text('January 2027'), findsOneWidget);
      final dayCell = find.byKey(const ValueKey('heatmap-2027-01-09'));
      await tester.ensureVisible(dayCell);
      await tester.pumpAndSettle();
      await tester.tap(dayCell);
      await tester.pumpAndSettle();
      expect(find.text('2027-01-09'), findsOneWidget);
      await tester.tap(find.byTooltip('Export CSV'));
      expect(exports.single['text'], contains('"2027-01-09","1","1"'));
      await tester.pageBack();
      await tester.pumpAndSettle();
      await tester.tap(find.text('Pattern strength'));
      await tester.pumpAndSettle();
      // Default scope is Practiced (compact list, not all 769 nodes).
      final practicedChip = find.text('Practiced');
      await tester.scrollUntilVisible(
        practicedChip,
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.ensureVisible(practicedChip);
      await tester.pumpAndSettle();
      expect(practicedChip, findsOneWidget);
      final subpatternsChip = find.text('Sub-patterns');
      expect(subpatternsChip, findsOneWidget);
      await tester.tap(subpatternsChip);
      await tester.pumpAndSettle();
      final showMore = find.textContaining('Show more (');
      await tester.scrollUntilVisible(
        showMore,
        300,
        scrollable: find.byType(Scrollable).first,
      );
      expect(showMore, findsOneWidget);
      expect(find.byTooltip('Strength formula'), findsOneWidget);
      await tester.tap(find.byTooltip('Strength formula'));
      await tester.pumpAndSettle();
      expect(find.textContaining('90 days'), findsOneWidget);
      await tester.tap(find.text('Close'));
      await tester.pumpAndSettle();
      await tester.pageBack();
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text('Recognition trend'),
        140,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(find.text('Recognition trend'));
      await tester.pumpAndSettle();
      expect(
        find.text('All patterns · last eight weeks · median seconds'),
        findsOneWidget,
      );
      await tester.pageBack();
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text('Confusion matrix'),
        140,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(find.text('Confusion matrix'));
      await tester.pumpAndSettle();
      expect(find.byType(DataTable), findsOneWidget);
      await tester.pageBack();
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text('Weekly reports'),
        -140,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.ensureVisible(find.text('Weekly reports'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Weekly reports'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('2027-01-03 to 2027-01-09'));
      await tester.pumpAndSettle();
      expect(find.text('Summary'), findsOneWidget);
      await tester.tap(find.byTooltip('Report actions'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Export JSON'));
      await tester.pumpAndSettle();
      expect(
        jsonDecode(
          exports.last['text'] as String,
        )['summary']['problems_solved'],
        1,
      );
    },
  );
}
