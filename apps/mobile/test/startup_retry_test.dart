import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pattern_studio/main.dart';
import 'package:pattern_studio/store.dart';

void main() {
  testWidgets('Retry recovers after startup storage fails', (tester) async {
    var loads = 0;
    final records = <String, Map<String, dynamic>>{};
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(platform, (call) async {
      if (call.method == 'load') {
        loads++;
        if (loads == 1)
          throw PlatformException(
            code: 'operation_failed',
            message: 'Temporary network failure',
          );
        return records.values.map(jsonEncode).toList();
      }
      if (call.method == 'commit') {
        for (final item in jsonDecode(call.arguments as String) as List) {
          records['${item['bucket']}:${item['id']}'] =
              Map<String, dynamic>.from(item as Map);
        }
      }
      return null;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(platform, null));
    await tester.pumpWidget(const PatternStudioApp());
    await tester.runAsync(() async {
      await Future<void>.delayed(const Duration(milliseconds: 150));
    });
    await tester.pumpAndSettle();
    expect(find.text('Retry'), findsOneWidget);
    await tester.tap(find.text('Retry'));
    await tester.runAsync(() async {
      await Future<void>.delayed(const Duration(milliseconds: 300));
    });
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(loads, 2);
    expect(find.byType(Home), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });
}
