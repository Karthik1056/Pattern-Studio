import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pattern_studio/daily.dart';
import 'package:pattern_studio/paste.dart';
import 'package:pattern_studio/practice_pages.dart';
import 'package:pattern_studio/practice_selection.dart';
import 'package:pattern_studio/reviews.dart';
import 'package:pattern_studio/studio.dart';
import 'package:pattern_studio/weekly_revision.dart';

import 'phase_one_test.dart' show seededStore;
import 'phase_two_test.dart' show attempt, exercise, window;

void main() {
  final problem = exercise('practice');
  Record jan(
    int day, {
    String result = 'solved',
    int confidence = 4,
    int hints = 0,
  }) => {
    ...attempt(
      'jan-$day',
      problem,
      window,
      DateTime(2027, 1, day, 13),
      confidence: confidence,
      result: result,
    ),
    'hints': hints,
  };

  final first = jan(1);
  final passed = jan(4);
  final cases =
      <({String name, List<Record> attempts, String? due, int? stage})>[
        (name: 'first solve', attempts: [first], due: '2027-01-04', stage: 0),
        (
          name: 'first unaided review',
          attempts: [passed, first],
          due: '2027-01-11',
          stage: 1,
        ),
        (
          name: 'second unaided review',
          attempts: [first, passed, jan(11)],
          due: '2027-01-25',
          stage: 2,
        ),
        (
          name: 'low confidence after a pass',
          attempts: [first, passed, jan(11, confidence: 2)],
          due: '2027-01-14',
          stage: 0,
        ),
        (
          name: 'hint use on a solved result',
          attempts: [first, passed, jan(11, hints: 1)],
          due: '2027-01-14',
          stage: 0,
        ),
        (
          name: 'failed review',
          attempts: [
            first,
            passed,
            jan(11, result: 'needed_solution'),
          ],
          due: '2027-01-12',
          stage: 0,
        ),
        (
          name: 'retry after failure',
          attempts: [
            first,
            passed,
            jan(11, result: 'abandoned'),
            jan(12),
          ],
          due: '2027-01-19',
          stage: 1,
        ),
        (
          name: 'failure before first solve',
          attempts: [jan(1, result: 'abandoned')],
          due: null,
          stage: null,
        ),
        (
          name: 'first solve with hints',
          attempts: [jan(1, result: 'solved_with_hints')],
          due: '2027-01-04',
          stage: 0,
        ),
        (
          name: 'maximum interval',
          attempts: [for (var day = 1; day <= 7; day++) jan(day)],
          due: '2027-05-07',
          stage: 5,
        ),
      ];
  for (final testCase in cases) {
    test('Review dates · ${testCase.name}', () {
      final schedule = reviewSchedule(testCase.attempts, '2027-01-31');
      expect(schedule?.dueOn, testCase.due);
      expect(schedule?.stage, testCase.stage);
    });
  }

  test(
    'Due list and Surprise use existing attempts across backup and edits',
    () async {
      final store = await seededStore();
      await store.saveAttempt(problem, first);
      var now = DateTime(2027, 1, 3, 13);
      final practice = DailyPractice(
        store,
        clock: () => now,
        random: Random(2),
      );
      expect(practice.reviewsDue(), isEmpty);
      now = DateTime(2027, 1, 4, 13);
      final restored = await seededStore();
      await restored.restore(store.exportJson());
      final roundTrip = DailyPractice(restored, clock: () => now);
      expect(roundTrip.reviewsDue().single.dueOn, '2027-01-04');
      await practice.openCard();
      final withoutBoost = surprisePool(
        problems: [problem],
        history: practice.history,
        events: [],
        today: practice.today,
        mode: SurpriseMode.any,
        cooldown: 14,
      ).candidates.single.weight;
      final surprise = await practice.openSurprise(
        practice.today,
        SurpriseMode.any,
      );
      expect(surprise, isNotNull);
      final event = store.get('surprise_events', surprise!.id)!;
      expect(event['weight'], closeTo(withoutBoost * 2, 1e-12));

      await restored.saveAttempt(problem, passed);
      expect(roundTrip.reviewsDue(), isEmpty);
      await restored.editAttempt({...passed, 'result': 'abandoned'});
      now = DateTime(2027, 1, 5, 13);
      expect(roundTrip.reviewsDue().single.dueOn, '2027-01-05');
    },
  );

  test(
    'Revision persists five distinct targets, logs once and carries over once',
    () async {
      final store = await seededStore();
      final easier = exercise('easy-repeat');
      final harder = exercise('hard-repeat');
      await store.saveAttempt(
        easier,
        attempt('easy-old', easier, window, DateTime(2026, 12, 20)),
      );
      await store.saveAttempt(
        harder,
        attempt(
          'hard-old',
          harder,
          window,
          DateTime(2026, 12, 20),
          confidence: 2,
        ),
      );
      var now = DateTime(2027, 1, 8);
      final practice = DailyPractice(
        store,
        clock: () => now,
        random: Random(4),
      );
      final revision = WeeklyRevision(practice);
      expect(await revision.openWeek(), isNull);
      now = DateTime(2027, 1, 9, 13);
      final opened = await Future.wait([
        revision.openWeek(),
        revision.openWeek(),
      ]);
      final session = opened.first!;
      expect(opened.last, session);
      final week = session['id'] as String;
      final targets = (session['items'] as List).cast<Record>();
      expect(targets.map((t) => t['node_id']).toSet(), hasLength(5));
      for (final domain
          in targets
              .map((t) => (t['node_id'] as String).split('.').first)
              .toSet()) {
        expect(
          targets
              .where((t) => (t['node_id'] as String).startsWith('$domain.'))
              .length,
          lessThanOrEqualTo(2),
        );
      }
      final repeated = targets.singleWhere((t) => t['mode'] == 'resurface');
      expect(repeated['problem_id'], harder['id']);
      final fresh = targets.firstWhere((t) => t['mode'] == 'fresh');
      final node = fresh['node_id'] as String;
      expect(revision.prompt([node]), contains(practice.nodeName(node)));
      const raw =
          '\nTITLE: Street lights\nDESCRIPTION:\nChoose a subset of lights.'
          '\n\nExample\n```\n4 2\n```\n';
      await revision.importFresh(week, node, raw);
      await revision.importFresh(week, node, raw);
      final freshTarget = (store.get('revisions', week)!['items'] as List)
          .cast<Record>()
          .firstWhere((t) => t['node_id'] == node);
      final imported = store.get(
        'problems',
        freshTarget['problem_id'] as String,
      )!;
      expect(imported['title'], 'Street lights');
      expect(imported['statement'], endsWith('Example\n```\n4 2\n```'));
      expect(
        store.entries('jobs').where((job) => job['raw'] == raw),
        hasLength(1),
      );
      final log = {
        ...attempt('revision-log', imported, node, now),
        'revision_id': week,
        'revision_node': node,
      };
      await store.saveAttempt(imported, log);
      await expectLater(
        store.saveAttempt(imported, {...log, 'id': 'duplicate'}),
        throwsFormatException,
      );
      final restored = await seededStore();
      await restored.restore(store.exportJson());
      expect(restored.get('revisions', week), store.get('revisions', week));
      expect(restored.revisionAttempts(week).single['id'], 'revision-log');
      now = DateTime(2027, 1, 12);
      expect(restored.revisionOpen(session, practice.today), isTrue);
      now = DateTime(2027, 1, 18);
      expect(restored.revisionOpen(session, practice.today), isFalse);
    },
  );

  testWidgets('Today opens a due problem and a weekly revision', (
    tester,
  ) async {
    final store = await seededStore();
    await store.saveAttempt(problem, first);
    final practice = DailyPractice(
      store,
      clock: () => DateTime(2027, 1, 9, 13),
      random: Random(5),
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
    final list = find.byType(Scrollable).first;
    await tester.scrollUntilVisible(
      find.text('Due today'),
      180,
      scrollable: list,
    );
    await tester.tap(find.text('Due today'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Exercise practice'));
    await tester.pumpAndSettle();
    expect(find.text('Log solution'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Weekly revision'),
      100,
      scrollable: list,
    );
    await tester.tap(find.text('Weekly revision'));
    await tester.pumpAndSettle();
    expect(find.text('This week · 0 of 5 logged'), findsOneWidget);
    await tester.tap(find.text('This week · 0 of 5 logged'));
    await tester.pumpAndSettle();
    expect(find.text('0 of 5 logged'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
