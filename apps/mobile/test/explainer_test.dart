import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pattern_studio/explainer.dart';

void main() {
  test('every pattern and sub-pattern produces a valid explainer', () {
    final raw = jsonDecode(
      File('assets/taxonomy.json').readAsStringSync(),
    ) as Map<String, dynamic>;
    final nodes = (raw['nodes'] as List).cast<Map<String, dynamic>>();
    final byId = {for (final n in nodes) n['id'] as String: n};
    var checked = 0;
    for (final node in nodes) {
      if (node['kind'] == 'domain') continue;
      final parent = byId[node['parent_id']];
      final doc = explainerForNode(node, parent: parent);
      final errors = verifyExplainer(doc);
      expect(errors, isEmpty, reason: '${node['id']}: $errors');
      expect(node['short_title'], isA<String>());
      expect((node['summary'] as String).isNotEmpty, isTrue, reason: node['id']);
      expect((node['explain_md'] as String).isNotEmpty, isTrue, reason: node['id']);
      checked++;
    }
    expect(checked, greaterThan(700));
  });

  test('verifier rejects broken explainers', () {
    expect(
      verifyExplainer({'viz': 'unknown', 'frames': [{'t': 0, 'caption': 'ok'}]}),
      isNotEmpty,
    );
    expect(
      verifyExplainer({
        'viz': 'array',
        'input': {'array': [1, 2]},
        'frames': [
          {
            't': 0,
            'caption': 'oob',
            'highlight': [{'idx': 5, 'style': 'enter'}],
          },
        ],
      }),
      isNotEmpty,
    );
    expect(
      verifyExplainer({
        'viz': 'array',
        'frames': [{'t': 0, 'caption': 'x' * 150}],
      }),
      isNotEmpty,
    );
    expect(
      verifyExplainer({
        'viz': 'array',
        'frames': [for (var i = 0; i < 45; i++) {'t': i, 'caption': 'step $i'}],
      }),
      isNotEmpty,
    );
    expect(
      verifyExplainer({
        'viz': 'array',
        'frames': [
          {'t': 0, 'caption': 'a', 'ops': {'pattern': 5, 'brute': 5}},
          {'t': 1, 'caption': 'b', 'ops': {'pattern': 3, 'brute': 6}},
        ],
      }),
      isNotEmpty,
    );
  });

  testWidgets('ExplainerPlayer steps and handles predict mode', (tester) async {
    final doc = explainerForNode({'id': 'ARR.SW.1', 'name': 'Fixed size window'});
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(child: ExplainerPlayer(doc: doc)),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Animated simulation'), findsOneWidget);
    expect(find.text('Level A'), findsOneWidget);
    await tester.tap(find.byTooltip('Step forward'));
    await tester.pumpAndSettle();
    expect(find.text('Add new, drop old'), findsOneWidget);
    await tester.tap(find.text('Add new, drop old'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Sum = 9'), findsOneWidget);
  });
}
