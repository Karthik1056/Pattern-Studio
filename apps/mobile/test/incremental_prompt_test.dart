import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pattern_studio/studio.dart';
import 'phase_one_test.dart' show seededStore;

void main() {
  test(
    'generationPrompt cycles 10 -> +5 -> +5 with all prior titles and summaries',
    () async {
      final store = await seededStore();
      final node = store.subpatterns.firstWhere(
        (n) => (n['canonical'] as List).any(
          (r) => r['source'] == 'leetcode' && r['verified'] == true,
        ),
      );
      final nodeId = node['id'] as String;

      // Cycle 1: 0 existing -> initial 10-problem prompt.
      final first = store.generationPrompt(nodeId, 'batch-1');
      expect(first, contains('Create 10 original'));
      expect(first, contains('All 10 problems'));
      expect(first, contains('SLOT: (1–10)'));
      expect(first, isNot(contains('Existing problems already')));

      // Import first batch of 10.
      await store.importBatch(
        'batch-1',
        nodeId,
        [
          for (var i = 1; i <= 10; i++)
            {
              'slot_index': i,
              'title': 'Window Quest $i',
              'statement':
                  'Track cargo crates along a dock for route $i. Return the longest safe stretch.\n\nConstraints\n1 <= n <= 10^5\n\nExample 1\nInput: [1, 2]\nOutput: 2',
            },
        ],
        'paste',
        'raw-1',
      );
      // Ensure strictly earlier timestamp for deterministic ordering check.
      await store.commit([
        store.row('batches', 'batch-1', {
          ...store.get('batches', 'batch-1')!,
          'created_at': '2026-12-20T00:00:00.000Z',
        }),
      ]);

      // Cycle 2: 10 existing -> +5 follow-up listing all 10.
      final second = store.generationPrompt(nodeId, 'batch-2');
      expect(second, contains('Create 5 new original'));
      expect(second, contains('All 5 problems'));
      expect(second, contains('SLOT: (1–5)'));
      expect(second, contains('batch-2'));
      expect(
        second,
        contains('Existing problems already in this sub-pattern (10 total'),
      );
      for (var i = 1; i <= 10; i++) {
        expect(
          second,
          contains(
            '$i. Window Quest $i — Track cargo crates along a dock for route $i.',
          ),
        );
      }
      // Summaries must exclude trailing Constraints / Example blocks.
      expect(second, isNot(contains('1 <= n <= 10^5')));
      expect(second, isNot(contains('Input: [1, 2]')));
      expect(second, contains(nodeId));
      expect(
        second,
        contains('exact subpattern as their intended primary approach'),
      );
      expect(second, contains('three distinct checked input/output examples'));

      // Explicit override still produces fresh 10-problem prompt.
      final fresh = store.generationPrompt(
        nodeId,
        'batch-fresh',
        includeExisting: false,
      );
      expect(fresh, contains('Create 10 original'));
      expect(fresh, isNot(contains('Existing problems already')));

      // Import second batch of 5.
      await store.importBatch(
        'batch-2',
        nodeId,
        [
          for (var i = 1; i <= 5; i++)
            {
              'slot_index': i,
              'title': 'Signal Relay $i',
              'statement': 'Monitor radio towers for window $i.\n\nInput\nArray A',
            },
        ],
        'paste',
        'raw-2',
      );
      await store.commit([
        store.row('batches', 'batch-2', {
          ...store.get('batches', 'batch-2')!,
          'created_at': '2026-12-21T00:00:00.000Z',
        }),
      ]);

      // Cycle 3: 15 existing -> +5 follow-up listing all 15 in order.
      final third = store.generationPrompt(nodeId, 'batch-3');
      expect(
        third,
        contains('Existing problems already in this sub-pattern (15 total'),
      );
      expect(third, contains('1. Window Quest 1 —'));
      expect(third, contains('10. Window Quest 10 —'));
      expect(third, contains('11. Signal Relay 1 — Monitor radio towers for window 1.'));
      expect(third, contains('15. Signal Relay 5 — Monitor radio towers for window 5.'));
      expect(third, isNot(contains('Array A')));
    },
  );

  test('summarizeProblem collapses whitespace and caps long statements', () async {
    final store = await seededStore();
    final longText =
        'Given an array of ${List.filled(40, 'sensor').join(' ')} readings, find the shortest subarray meeting the threshold.\n\nConstraints\n1 <= n <= 10^5';
    final summary = store.summarizeProblem(longText);
    expect(summary.length, lessThanOrEqualTo(161));
    expect(summary, isNot(contains('\n')));
    expect(summary, isNot(contains('Constraints')));
    expect(summary, endsWith('…'));
  });

  testWidgets(
    'Studio switches Copy prompt to (+5), hides empty slots for 5-problem set, and warns on duplicate titles',
    (tester) async {
      String? copied;
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, (call) async {
            if (call.method == 'Clipboard.setData') {
              copied = (call.arguments as Map)['text'] as String?;
            }
            return null;
          });
      addTearDown(() {
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(SystemChannels.platform, null);
      });

      final store = await seededStore();
      final nodeId = store.subpatterns.first['id'] as String;

      await store.importBatch(
        'b1',
        nodeId,
        [
          for (var i = 1; i <= 10; i++)
            {
              'slot_index': i,
              'title': 'Set One $i',
              'statement': 'First set problem $i.',
            },
        ],
        'paste',
        'raw-1',
      );
      await store.commit([
        store.row('batches', 'b1', {
          ...store.get('batches', 'b1')!,
          'created_at': '2026-12-20T00:00:00.000Z',
        }),
      ]);
      await store.importBatch(
        'b2',
        nodeId,
        [
          for (var i = 1; i <= 5; i++)
            {
              'slot_index': i,
              'title': 'Set Two $i',
              'statement': 'Second set problem $i.',
            },
        ],
        'paste',
        'raw-2',
      );
      await store.commit([
        store.row('batches', 'b2', {
          ...store.get('batches', 'b2')!,
          'created_at': '2026-12-21T00:00:00.000Z',
        }),
      ]);

      await tester.pumpWidget(
        MaterialApp(
          home: Studio(
            store: store,
            id: nodeId,
            config: GenerationConfig(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Shows (+5) button and copies follow-up prompt with all 15 questions.
      expect(find.text('Copy prompt (+5)'), findsOneWidget);
      await tester.tap(find.text('Copy prompt (+5)'));
      await tester.pumpAndSettle();
      expect(copied, contains('Create 5 new original'));
      expect(copied, contains('15 total'));
      expect(copied, contains('Set One 1'));
      expect(copied, contains('Set Two 5'));

      // Active (newest) batch has 5 problems; no empty filler slots.
      expect(find.text('Empty slot'), findsNothing);
      expect(find.text('Set Two 1'), findsOneWidget);
      expect(find.text('Practice set 2 (5 problems)'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('Set Two 5'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Set Two 5'), findsOneWidget);

      // Paste preview warns about existing title and shows accurate count label.
      await tester.scrollUntilVisible(
        find.text('Paste problems'),
        -200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(find.text('Paste problems'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byType(TextField),
        [
          'TITLE: Set One 1\nDESCRIPTION:\nDuplicate title check.',
          for (var i = 2; i <= 5; i++)
            'TITLE: Fresh One $i\nDESCRIPTION:\nBrand new problem $i.',
        ].join('\n=====\n'),
      );
      await tester.tap(find.text('Preview import'));
      await tester.pumpAndSettle();
      final importScroll = find.descendant(
        of: find.byType(BatchImport),
        matching: find.byType(Scrollable),
      );
      await tester.scrollUntilVisible(
        find.textContaining('Possible repeat'),
        200,
        scrollable: importScroll.first,
      );
      expect(
        find.textContaining('Possible repeat'),
        findsOneWidget,
      );
      await tester.scrollUntilVisible(
        find.text('Import 5 problems'),
        200,
        scrollable: importScroll.first,
      );
      expect(find.text('Import 5 problems'), findsOneWidget);
    },
  );
}
