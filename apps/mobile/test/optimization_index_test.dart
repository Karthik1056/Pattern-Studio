import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pattern_studio/daily.dart';
import 'package:pattern_studio/practice_pages.dart';
import 'phase_one_test.dart' show seededStore;

void main() {
  test(
    'Store indexes nodeById, childrenOf, sheetItemsFor, and problemsForNode stay fresh across mutations',
    () async {
      final store = await seededStore();
      final arrSw = store.nodeById('ARR.SW');
      expect(arrSw, isNotNull);
      expect(arrSw!['id'], 'ARR.SW');

      final initialChildren = store.childrenOf('ARR.SW', kind: 'subpattern');
      expect(initialChildren, isNotEmpty);

      // Adding a custom sub-pattern invalidates nodeById + childrenOf.
      await store.createSubpattern('ARR.SW', 'Custom Window Variant');
      final updatedChildren = store.childrenOf('ARR.SW', kind: 'subpattern');
      expect(updatedChildren.length, initialChildren.length + 1);
      final added = updatedChildren.firstWhere(
        (n) => n['name'] == 'Custom Window Variant',
      );
      expect(store.nodeById(added['id'] as String)?['name'], 'Custom Window Variant');

      // Importing a problem invalidates problemsForNode.
      expect(store.problemsForNode('ARR.SW.9'), isEmpty);
      await store.importBatch(
        'idx-batch',
        'ARR.SW.9',
        [
          {
            'slot_index': 1,
            'title': 'Indexed Problem',
            'statement': 'Check index invalidation.',
          },
        ],
        'paste',
        'raw',
      );
      expect(store.problemsForNode('ARR.SW.9'), hasLength(1));

      // Importing a sheet invalidates sheetItemsFor and keeps deterministic ordering.
      await store.importSheetFile(
        'sheet,section,order,title,source,source_id\n'
        'Index Sheet,Basics,2,Second,other,2\n'
        'Index Sheet,Basics,1,First,other,1\n',
      );
      final items = store.sheetItemsFor('custom:index sheet');
      expect(items, hasLength(2));
      expect(items.first['order'], 1);
      expect(items.last['order'], 2);
    },
  );

  testWidgets(
    'SheetDetail paginates large sections at 40 items and keeps full solved counts',
    (tester) async {
      final store = await seededStore();
      final csvLines = <String>[
        'sheet,section,order,title,source,source_id',
        for (var i = 1; i <= 55; i++)
          'Big Sheet,Large Section,$i,Problem $i,other,big-$i',
      ];
      await store.importSheetFile(csvLines.join('\n'));
      final sheet = store.get('sheets', 'custom:big sheet')!;
      final practice = DailyPractice(store);

      await tester.pumpWidget(
        MaterialApp(
          home: SheetDetail(practice: practice, sheet: sheet),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('0 / 55 solved'), findsNWidgets(2));
      await tester.scrollUntilVisible(
        find.text('Large Section'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(find.text('Large Section'));
      await tester.pumpAndSettle();

      final showMore = find.text('Show more (15 remaining)');
      await tester.scrollUntilVisible(
        showMore,
        300,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.ensureVisible(showMore);
      await tester.pumpAndSettle();
      expect(showMore, findsOneWidget);
      expect(find.text('Problem 55'), findsNothing);

      await tester.tap(showMore);
      await tester.pumpAndSettle();
      final problem55 = find.text('Problem 55');
      await tester.scrollUntilVisible(
        problem55,
        300,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.ensureVisible(problem55);
      await tester.pumpAndSettle();
      expect(problem55, findsOneWidget);
    },
  );

  testWidgets(
    'SheetDetail collapses named subsections until tapped',
    (tester) async {
      final store = await seededStore();
      await store.importSheetFile(
        'sheet,section,subsection,order,title,source,source_id\n'
        'Sub Sheet,Beginner Problems,Patterns,1,Pattern 1,other,p1\n'
        'Sub Sheet,Beginner Problems,Basic Maths,2,Count Digits,other,p2\n',
      );
      final sheet = store.get('sheets', 'custom:sub sheet')!;
      final practice = DailyPractice(store);

      await tester.pumpWidget(
        MaterialApp(
          home: SheetDetail(practice: practice, sheet: sheet),
        ),
      );
      await tester.pumpAndSettle();

      await tester.scrollUntilVisible(
        find.text('Beginner Problems'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(find.text('Beginner Problems'));
      await tester.pumpAndSettle();

      // Subsections visible, their child problems stay collapsed.
      expect(find.text('Patterns'), findsOneWidget);
      expect(find.text('Basic Maths'), findsOneWidget);
      expect(find.text('Pattern 1'), findsNothing);
      expect(find.text('Count Digits'), findsNothing);

      // Expanding one subsection reveals only its problems.
      await tester.tap(find.text('Patterns'));
      await tester.pumpAndSettle();
      expect(find.text('Pattern 1'), findsOneWidget);
      expect(find.text('Count Digits'), findsNothing);
    },
  );
}
