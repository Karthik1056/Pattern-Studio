import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:pattern_studio/daily.dart';
import 'package:pattern_studio/practice_selection.dart';
import 'phase_one_test.dart' show seededStore;

void main() {
  test(
    'Slot A locks onto an active sub-pattern until 5 distinct problems are solved, then advances',
    () async {
      var now = DateTime(2026, 12, 10, 9);
      final store = await seededStore();
      final practice = DailyPractice(
        store,
        clock: () => now,
        random: Random(7),
      );

      // Day 1: opens card with an eligible sub-pattern and user starts Slot A.
      final day1 = await practice.openCard();
      final firstNode = practice.item(day1, 'A')['node_id'] as String;
      await practice.start(localDay(now), 'A');

      // Day 2: still locked on firstNode because it was started (0/5 solved).
      now = DateTime(2026, 12, 11, 9);
      final day2 = await practice.openCard();
      expect(practice.item(day2, 'A')['node_id'], firstNode);
      expect(practice.item(day2, 'A')['reason'], contains('0/5'));

      // Solve 4 distinct problems in firstNode -> still stays locked (4/5).
      await store.importBatch(
        'mastery-batch',
        firstNode,
        [
          for (var i = 1; i <= 5; i++)
            {
              'slot_index': i,
              'title': 'Mastery Problem $i',
              'statement': 'Statement $i',
            },
        ],
        'paste',
        'raw',
      );
      for (var i = 1; i <= 4; i++) {
        final problem = store.get('problems', 'mastery-batch:$i')!;
        await store.saveAttempt(problem, {
          'id': 'attempt-$i',
          'problem_id': problem['id'],
          'subpattern_id': firstNode,
          'secondary': <String>[],
          'result': 'solved',
          'hints': 0,
          'confidence': 4,
          'created_at': now.add(Duration(minutes: i)).toUtc().toIso8601String(),
          'local_day': localDay(now),
          'raw_paste': 'solved $i',
          'code': 'code',
        });
      }

      // Day 3: still locked at 4/5 solved.
      now = DateTime(2026, 12, 12, 9);
      final day3 = await practice.openCard();
      expect(practice.item(day3, 'A')['node_id'], firstNode);
      expect(practice.item(day3, 'A')['reason'], contains('4/5'));

      // Re-solving problem 1 does NOT count as a 5th distinct problem.
      final p1 = store.get('problems', 'mastery-batch:1')!;
      await store.saveAttempt(p1, {
        'id': 'attempt-dup',
        'problem_id': p1['id'],
        'subpattern_id': firstNode,
        'secondary': <String>[],
        'result': 'solved',
        'hints': 0,
        'confidence': 4,
        'created_at': now.add(const Duration(minutes: 10)).toUtc().toIso8601String(),
        'local_day': localDay(now),
        'raw_paste': 'solved dup',
        'code': 'code',
      });
      now = DateTime(2026, 12, 13, 9);
      final day4 = await practice.openCard();
      expect(practice.item(day4, 'A')['node_id'], firstNode);
      expect(practice.item(day4, 'A')['reason'], contains('4/5'));

      // Explicit regenerate still rotates away if user wants a different one.
      final regenerated = await practice.openCard(regenerate: true);
      expect(practice.item(regenerated, 'A')['node_id'], isNot(firstNode));

      // Solving the 5th distinct problem completes mastery -> next day advances.
      final p5 = store.get('problems', 'mastery-batch:5')!;
      await store.saveAttempt(p5, {
        'id': 'attempt-5',
        'problem_id': p5['id'],
        'subpattern_id': firstNode,
        'secondary': <String>[],
        'result': 'solved',
        'hints': 0,
        'confidence': 5,
        'created_at': now.add(const Duration(minutes: 20)).toUtc().toIso8601String(),
        'local_day': localDay(now),
        'raw_paste': 'solved 5',
        'code': 'code',
      });
      now = DateTime(2026, 12, 14, 9);
      final day5 = await practice.openCard();
      expect(practice.item(day5, 'A')['node_id'], isNot(firstNode));
    },
  );
}
