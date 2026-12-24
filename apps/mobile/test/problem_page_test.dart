import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pattern_studio/paste.dart';
import 'package:pattern_studio/store.dart';
import 'package:pattern_studio/studio.dart';

Future<Store> _seededStore() async {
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
  test('parseProblemSections separates question, constraints, and examples while dropping standalone hint/input/output', () {
    const generated = '''
Given an array of integers, find the maximum subarray sum.

Constraints
1 <= n <= 10^5
-10^4 <= a[i] <= 10^4

Example 1
Input:
nums = [-2, 1, -3, 4]
Output:
4
Explanation:
Subarray [4] has the largest sum.

Example 2
Input:
nums = [1]
Output:
1
Explanation:
Single element.

Example 3
Input:
nums = [5, 4, -1, 7, 8]
Output:
23
Explanation:
Whole array.
''';
    final sections = parseProblemSections(generated);
    expect(sections.map((s) => s.title), [
      'Question',
      'Constraints',
      'Example 1',
      'Example 2',
      'Example 3',
    ]);
    expect(sections[2].body, contains('Input:'));
    expect(sections[2].body, contains('Output:'));
    expect(sections[2].body, contains('Explanation:'));

    const withIoAndHint = '''
Find two indices that sum to target.

Input
First line has n and target.

Output
Print two indices.

Constraints
2 <= n <= 10^4

Hints
Try using a hash map.

Example 1
Input:
[2, 7, 11], 9
Output:
[0, 1]
''';
    final cleaned = parseProblemSections(withIoAndHint);
    expect(cleaned.map((s) => s.title), [
      'Question',
      'Constraints',
      'Example 1',
    ]);
    expect(cleaned.any((s) => s.body.contains('First line has n')), isFalse);
    expect(cleaned.any((s) => s.body.contains('Print two indices')), isFalse);
    expect(cleaned.any((s) => s.body.contains('hash map')), isFalse);
  });

  testWidgets('ProblemPage shows neobrutalist boxes and hides removed controls', (tester) async {
    final store = await _seededStore();
    final problem = <String, Object?>{
      'id': 'prob-1',
      'title': 'Window Budget',
      'source': 'generated',
      'slot_index': 1,
      'target_subpattern_id': 'ARR.SW.1',
      'statement':
          'Find the max sum of size k.\n\nInput\nAn integer array and k.\n\nOutput\nAn integer.\n\nConstraints\n1 <= k <= n\n\nExample 1\nInput:\n[1,2,3], k=2\nOutput:\n5\n\nExample 2\nInput:\n[4,1], k=1\nOutput:\n4\n\nExample 3\nInput:\n[2,2,2], k=3\nOutput:\n6\n\nHint: Slide the window.',
    };
    await store.commit([store.row('problems', 'prob-1', problem)]);

    await tester.pumpWidget(
      MaterialApp(
        home: ProblemPage(store: store, problem: problem),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Question'), findsOneWidget);
    expect(find.text('Constraints'), findsOneWidget);
    expect(find.text('Example 1'), findsOneWidget);
    expect(find.text('Example 2'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Example 3'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Example 3'), findsOneWidget);
    expect(find.text('An integer array and k.'), findsNothing);
    expect(find.text('An integer.'), findsNothing);
    expect(find.textContaining('Slide the window'), findsNothing);

    await tester.scrollUntilVisible(
      find.text('Log solution'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Start timer'), findsNothing);
    expect(find.text('I recognized the pattern'), findsNothing);
    expect(find.text('Copy log template'), findsNothing);
    expect(find.text('Hints'), findsNothing);
    expect(find.text('Log solution'), findsOneWidget);
    expect(find.text('Prompts'), findsNothing);
  });

  testWidgets('sheet problem supports in-app source view and inline statement paste', (tester) async {
    final calls = <MethodCall>[];
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(platform, (call) async {
      calls.add(call);
      return null;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(platform, null));

    final store = await _seededStore();
    final problem = <String, Object?>{
      'id': 'external:source:cses:1068',
      'title': 'Weird Algorithm',
      'source': 'cses',
      'source_id': '1068',
      'url': 'https://cses.fi/problemset/task/1068/',
      'catalogue_only': true,
    };
    await store.commit([store.row('problems', problem['id'] as String, problem)]);

    await tester.pumpWidget(
      MaterialApp(
        home: ProblemPage(store: store, problem: problem),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('View problem in app'), findsOneWidget);
    expect(find.text('Add / Paste statement'), findsOneWidget);
    expect(find.text('Open in browser'), findsNothing);
    expect(find.text('Prompts'), findsNothing);

    await tester.tap(find.text('View problem in app'));
    await tester.pumpAndSettle();
    final openCall = calls.singleWhere((c) => c.method == 'openInApp');
    expect((openCall.arguments as Map)['url'], 'https://cses.fi/problemset/task/1068/');
    expect((openCall.arguments as Map)['title'], 'Weird Algorithm');

    await tester.tap(find.text('Add / Paste statement'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byType(TextFormField),
      'Consider an algorithm that takes a positive integer n.',
    );
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();

    expect(
      find.text('Consider an algorithm that takes a positive integer n.'),
      findsOneWidget,
    );
    expect(store.get('problems', 'external:source:cses:1068')?['catalogue_only'], isFalse);
  });

  test('CSV sheet import preserves optional statement column', () async {
    final store = await _seededStore();
    final added = await store.importSheetFile(
      'sheet,section,order,title,source,source_id,url,statement\n'
      'Custom,Intro,1,Weird Algorithm,cses,1068,https://cses.fi/problemset/task/1068/,Simulate the Collatz rule.',
    );
    expect(added, 1);
    final saved = store.get('problems', 'external:source:cses:1068')!;
    expect(saved['statement'], 'Simulate the Collatz rule.');
    expect(saved['catalogue_only'], isFalse);
  });

  test('formatMathText normalizes caret, unicode, and flattened LeetCode constraint powers', () {
    expect(
      formatMathText('1 <= nums.length <= 105\n-109 <= nums[i] <= 109\n-231 <= x <= 231 - 1', isConstraints: true),
      '1 <= nums.length <= 10^5\n-10^9 <= nums[i] <= 10^9\n-2^31 <= x <= 2^31 - 1',
    );
    expect(formatMathText('10⁵ + 2³¹', isConstraints: true), '10^5 + 2^31');
    // Normal numbers outside constraints stay untouched.
    expect(formatMathText('Output: 105', isConstraints: false), 'Output: 105');
    // Plural Examples: heading is dropped from Constraints.
    final parsed = parseProblemSections(
      'Find max.\n\nConstraints:\n* 1 <= n <= 10^5\nExamples:\nExample 1:\nInput: 1\nOutput: 1',
    );
    expect(parsed.map((s) => s.title), ['Question', 'Constraints', 'Example 1']);
    expect(parsed[1].body, isNot(contains('Examples')));
  });

  testWidgets('ProblemPage renders constraint powers as raised superscripts', (tester) async {
    final store = await _seededStore();
    final problem = <String, Object?>{
      'id': 'external:source:leetcode:217',
      'title': 'Contains Duplicate',
      'source': 'leetcode',
      'source_id': '217',
      'statement':
          'Given an integer array nums, return true if any value appears at least twice.\n\nConstraints:\n1 <= nums.length <= 105\n-109 <= nums[i] <= 109\n-2^31 <= k <= 2^31 - 1\n\nExample 1:\nInput: [105]\nOutput: 105',
    };
    await store.commit([store.row('problems', problem['id'] as String, problem)]);

    await tester.pumpWidget(
      MaterialApp(
        home: ProblemPage(store: store, problem: problem),
      ),
    );
    await tester.pumpAndSettle();

    // Raised superscript text widgets created for 5, 9, and 31.
    expect(find.text('5'), findsOneWidget);
    expect(find.text('9'), findsNWidgets(2));
    expect(find.text('31'), findsNWidgets(2));
    // Example 1 stays literal 105.
    expect(find.textContaining('105'), findsAtLeastNWidgets(1));
  });
}
