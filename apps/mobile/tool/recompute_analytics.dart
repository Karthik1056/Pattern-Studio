import 'dart:convert';
import 'dart:io';

import '../lib/analytics.dart';
import '../lib/paste.dart';
import '../lib/weekly_report.dart';

void main(List<String> args) {
  if (args.length < 2 ||
      (args.length != 2 && args.length != 4) ||
      (args.length == 4 &&
          !['--csv', '--report', '--markdown'].contains(args[2]))) {
    stderr.writeln(
      'Usage: dart tool/recompute_analytics.dart BACKUP.json YYYY-MM-DD '
      '[--csv METRIC | --report SUNDAY | --markdown SUNDAY]',
    );
    exitCode = 64;
    return;
  }
  try {
    final backup = jsonDecode(File(args[0]).readAsStringSync()) as Record;
    if (backup['version'] != 1)
      throw const FormatException('Unsupported backup version.');
    final seedFile = File.fromUri(
      Platform.script.resolve('../assets/taxonomy.json'),
    );
    final seed = jsonDecode(seedFile.readAsStringSync()) as Record;
    final edits = backup['edits'] as Record? ?? {};
    Iterable<Record> collection(String key) =>
        (backup[key] as Record? ?? {}).values.cast<Record>();
    final analytics = Analytics(
      asOf: args[1],
      nodes: [
        for (final node in [
          ...(seed['nodes'] as List).cast<Record>(),
          ...collection('custom_nodes'),
        ])
          {...node, ...?edits[node['id']] as Record?},
      ],
      data: {for (final key in analyticsBuckets) key: collection(key)},
    );
    const json = JsonEncoder.withIndent('  ');
    if (args.length == 2) {
      stdout.writeln(
        json.convert({
          for (final entry in analytics.tables.entries)
            entry.key: entry.value.rows,
        }),
      );
    } else if (args[2] == '--csv') {
      final table = analytics.tables[args[3]];
      if (table == null) throw FormatException('Unknown metric ${args[3]}.');
      stdout.write(table.csv());
    } else {
      final report = buildWeeklyReport(analytics, args[3]);
      stdout.writeln(
        args[2] == '--markdown' ? report.markdown : json.convert(report.data),
      );
    }
  } on FormatException catch (error) {
    stderr.writeln(error.message);
    exitCode = 65;
  } on FileSystemException catch (error) {
    stderr.writeln(error.message);
    exitCode = 66;
  }
}
