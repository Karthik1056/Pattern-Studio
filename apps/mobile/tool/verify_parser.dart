import 'dart:io';

import '../lib/paste.dart';

void check(bool actual, String description) {
  if (!actual) throw StateError(description);
}

String fixture(String name) => File.fromUri(
  Platform.script.resolve('../../../tests/fixtures/paste/$name.txt'),
).readAsStringSync();

void main() {
  final labelled = parsePaste(fixture('labelled'));
  check(labelled.title == 'Spike Control', 'labelled title');
  check(labelled.language == 'cpp', 'labelled language');
  check(
    labelled.recognitionSeconds == 240 && labelled.solveSeconds == 2100,
    'durations',
  );
  check(
    labelled.raw == fixture('labelled') &&
        labelled.fields['TRACE'] == 'sum, spikes',
    'raw paste and extra header',
  );
  check(
    labelled.code.contains('#include') && !labelled.code.contains('```'),
    'strip outer fence',
  );

  final statement = parsePaste(fixture('statement'));
  check(
    statement.title == 'Duplicate Pairs' && statement.code.isEmpty,
    'statement only',
  );

  final free = parsePaste(fixture('free'));
  check(
    free.title == 'Hill Emergency Posts' && free.code.contains('#include'),
    'free paste',
  );
  check(
    free.fields['NOTES']!.contains('Clip the right endpoint'),
    'free notes',
  );

  final malformed = parsePaste(fixture('malformed'));
  check(
    malformed.fields['SUBPATTERN'] == 'Imaginary Window',
    'retain unmatched label',
  );
  check(
    malformed.warnings.isNotEmpty && malformed.code.contains('#include'),
    'retain malformed code',
  );

  final bulk = splitBulk(fixture('bulk')).map(parsePaste).toList();
  check(
    bulk.length == 3 && bulk[2].title == 'Spike Control',
    'both delimiters',
  );
  check(
    splitBulk(
          'TITLE: A\nCODE:\n```text\n=====\n```\n=====\nTITLE: B\n',
        ).length ==
        2,
    'delimiters inside fences',
  );
  check(
    duration('45s') == 45 &&
        duration('1h20m') == 4800 &&
        duration('35') == 2100,
    'duration syntax',
  );
  stdout.writeln('5 Appendix B fixture scenarios passed in Dart.');
}
