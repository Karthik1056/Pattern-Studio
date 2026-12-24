import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pattern_studio/coverage.dart';
import 'package:pattern_studio/coverage_page.dart';
import 'package:pattern_studio/logger.dart';
import 'package:pattern_studio/paste.dart';
import 'package:pattern_studio/proxy.dart';

import 'phase_one_test.dart' show seededStore;

class _OfflineProxy extends GenerationConfig {
  @override
  Future<Record> json(String method, String path, {Record? body}) async {
    throw const FormatException('Proxy offline');
  }
}

class _LabelProxy extends GenerationConfig {
  Record? sent;

  @override
  Future<Record> json(String method, String path, {Record? body}) async {
    sent = body;
    return {
      'primary_subpattern': 'ARR.SW.9',
      'secondary_subpatterns': ['ARR.SW.3'],
      'confidence': 0.42,
      'response_hash': 'a' * 64,
    };
  }
}

void main() {
  test(
    'coverage distinguishes failed refreshes from zero unmapped labels',
    () async {
      final store = await seededStore();
      final now = DateTime.utc(2026, 12, 18, 12);
      final coverage = Coverage(store, clock: () => now);
      expect(
        coverage.sources.firstWhere((s) => s['id'] == 'codeforces')['unmapped'],
        isNull,
      );
      final row = <String, dynamic>{
        'id': 'codeforces',
        'status': 'fresh',
        'fetched_at': now.toIso8601String(),
        'tags': 2,
        'mapped': 1,
        'unmapped': 1,
        'ignored': 0,
        'problems': 3,
      };
      await coverage.saveReport({
        'version': 1,
        'audited_at': now.toIso8601String(),
        'sources': [row],
        'inbox': [
          {
            'source': 'codeforces',
            'label': 'extra tag',
            'status': 'open',
            'examples': [],
          },
        ],
      });
      final gap = coverage.inbox.singleWhere((r) => r['label'] == 'extra tag');
      await expectLater(
        coverage.resolve(gap, node: 'not-a-valid-id'),
        throwsFormatException,
      );
      await coverage.resolve(gap, node: 'ARR.SW.9');
      await coverage.markRefreshFailed();
      final cf = coverage.sources.firstWhere((s) => s['id'] == 'codeforces');
      expect(cf['status'], 'stale');
      expect(cf['unmapped'], 0);
      expect(cf['mapped'], 2);
      final restored = await seededStore();
      await restored.restore(store.exportJson());
      expect(
        Coverage(restored, clock: () => now).decisions.single['node_id'],
        'ARR.SW.9',
      );
    },
  );

  test(
    'hosted labels require a known pattern and keep provider metadata',
    () async {
      final store = await seededStore();
      final proposal = <String, dynamic>{
        'primary_subpattern': 'ARR.SW.9',
        'secondary_subpatterns': ['ARR.SW.3'],
        'confidence': 0.42,
        'response_hash': 'a' * 64,
      };
      final output = reviewedSuggestion(proposal, store.validSubpattern);
      expect(output['primary_subpattern'], 'ARR.SW.9');
      expect(
        () => reviewedSuggestion(<String, dynamic>{
          ...proposal,
          'secondary_subpatterns': ['made-up'],
        }, store.validSubpattern),
        throwsFormatException,
      );
      expect(
        () => reviewedSuggestion(<String, dynamic>{
          ...proposal,
          'response_hash': 'invalid',
        }, store.validSubpattern),
        throwsFormatException,
      );
    },
  );
  test(
    'import preserves public ratings and saves a single sheet membership',
    () async {
      final store = await seededStore();
      final coverage = Coverage(store);
      const metadata = {
        'source': 'codeforces',
        'source_id': '2014A',
        'title': 'Reference task',
        'url': 'https://codeforces.com/problemset/problem/2014/A',
        'rating': 900,
        'tags': ['binary search'],
      };
      expect(await coverage.addToSheet(metadata), 1);
      expect(await coverage.addToSheet(metadata), 0);
      final problem = store
          .entries('problems')
          .singleWhere((p) => p['title'] == 'Reference task');
      expect(problem['rating'], 900);
      expect(problem['difficulty'], isNull);
      expect(problem['statement'], isNull);
      await store.createSubpattern(
        'ARR.SW',
        'Local window variant',
        definition: 'A local variant of sliding window.',
        coverageItem: {'source': 'codeforces', 'label': 'my new tag'},
      );
      final id = coverage.decisions.single['node_id'] as String;
      expect(store.validSubpattern(id), isTrue);
      final restored = await seededStore();
      await restored.restore(store.exportJson());
      expect(Coverage(restored).decisions.single['node_id'], id);
    },
  );

  testWidgets('Coverage keeps bundled results visible when refresh fails', (
    tester,
  ) async {
    final store = await seededStore();
    await tester.pumpWidget(
      MaterialApp(
        home: CoveragePage(store: store, proxy: _OfflineProxy()),
      ),
    );
    expect(find.text('Source coverage'), findsOneWidget);
    expect(find.textContaining('74 of 74 mapped'), findsOneWidget);
    await tester.tap(find.byTooltip('Refresh sources'));
    await tester.pumpAndSettle();
    expect(find.text('Proxy offline'), findsOneWidget);
    expect(find.textContaining('74 of 74 mapped'), findsOneWidget);
  });

  testWidgets(
    'Logger applies AI labels only after confirmation and keeps the raw paste',
    (tester) async {
      final store = await seededStore();
      final proxy = _LabelProxy();
      const raw =
          'TITLE: Ready to review\nDESCRIPTION:\nFind the window.\n'
          'CODE:\nprivateCode()\nNOTES:\nprivate note';
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => Scaffold(
              body: TextButton(
                onPressed: () => Navigator.push<String>(
                  context,
                  MaterialPageRoute(
                    builder: (_) => Confirmation(
                      store: store,
                      draft: parsePaste(raw),
                      hosted: proxy,
                    ),
                  ),
                ),
                child: const Text('Open confirmation'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Open confirmation'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Suggest labels with AI'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Send statement'));
      await tester.pumpAndSettle();
      expect(proxy.sent, {
        'title': 'Ready to review',
        'statement': 'Find the window.',
      });
      expect(find.text('Choose a sub-pattern'), findsOneWidget);
      expect(find.text('Low confidence'), findsOneWidget);
      expect(store.entries('attempts'), isEmpty);
      final formScroll = find
          .descendant(
            of: find.byType(Confirmation),
            matching: find.byType(Scrollable),
          )
          .first;
      await tester.scrollUntilVisible(
        find.text('Use suggested labels'),
        150,
        scrollable: formScroll,
      );
      await tester.tap(find.text('Use suggested labels'));
      await tester.pumpAndSettle();
      final save = find.text('Save attempt');
      await tester.scrollUntilVisible(save, 260, scrollable: formScroll);
      await tester.ensureVisible(save);
      await tester.pumpAndSettle();
      await tester.tap(save);
      await tester.pumpAndSettle();
      final attempt = store.entries('attempts').single;
      expect(attempt['subpattern_id'], 'ARR.SW.9');
      expect(attempt['raw_paste'], raw);
      expect(attempt['suggested_node_id'], 'ARR.SW.9');
      expect(store.entries('llm_calls').single['response_hash'], 'a' * 64);
    },
  );
}
