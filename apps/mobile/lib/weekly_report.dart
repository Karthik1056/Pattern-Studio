import 'analytics.dart';
import 'paste.dart';
import 'practice_selection.dart';
import 'reviews.dart';

String latestReportSunday(DateTime now) {
  final today = localDay(now);
  final daysBack = now.weekday % 7;
  return shiftDay(today, daysBack == 0 && now.hour < 8 ? -7 : -daysBack);
}

class WeeklyReport {
  const WeeklyReport(this.sunday, this.data, this.markdown);

  final String sunday;
  final Record data;
  final String markdown;

  Record toRecord() => {'id': sunday, 'data': data, 'markdown': markdown};
}

WeeklyReport buildWeeklyReport(Analytics source, String sunday) {
  if (!validLocalDay(sunday) ||
      DateTime.parse(sunday).weekday != DateTime.sunday) {
    throw const FormatException('Choose a Sunday in YYYY-MM-DD format.');
  }
  final through = shiftDay(sunday, -1);
  final from = shiftDay(sunday, -7);
  final priorEnd = shiftDay(through, -7);
  final current = Analytics(
    asOf: through,
    nodes: source.nodes,
    data: source.data,
  );
  final prior = Analytics(
    asOf: priorEnd,
    nodes: source.nodes,
    data: source.data,
  );
  final period = current.attempts
      .where((a) => attemptDay(a)!.compareTo(from) >= 0)
      .toList();
  final previousPeriod = prior.attempts
      .where((a) => attemptDay(a)!.compareTo(shiftDay(from, -7)) >= 0)
      .toList();

  final previousScores = {
    for (final row in prior.strength.rows) row['node_id']: row,
  };
  final change = <Record>[];
  for (final row in current.strength.rows.where(
    (r) => r['level'] == 'subpattern',
  )) {
    final before = previousScores[row['node_id']]!;
    final old = before['strength'] as double?;
    final value = row['strength'] as double?;
    if (value == null || old == null || (value - old).abs() < 1e-9) continue;
    change.add(
      withSample(
        {
          'node_id': row['node_id'],
          'name': row['name'],
          'before': old,
          'after': value,
          'delta': value - old,
          'previous_samples': before['samples'],
          'current_samples': row['samples'],
        },
        row['samples'] as int,
        'recent attempt',
      ),
    );
  }
  change.sort((a, b) => (b['delta'] as double).compareTo(a['delta'] as double));

  final trend = <Record>[];
  for (final mode in ['Blind', 'Resurface', 'Guided', 'Unspecified']) {
    Iterable<int> times(Iterable<Record> attempts) => attempts
        .where((a) => recognitionMode(a) == mode)
        .map((a) => nonnegative(a['recognition_seconds']))
        .nonNulls;
    final before = times(previousPeriod).toList(),
        after = times(period).toList();
    if (before.isEmpty && after.isEmpty) continue;
    trend.add(
      withSample(
        {
          'mode': mode,
          'previous_median_seconds': median(before),
          'median_seconds': median(after),
          'previous_samples': before.length,
        },
        after.length,
        'timed attempt',
      ),
    );
  }

  final confusions =
      current
          .confusionFor(
            current.guesses.where(
              (g) => g.day.compareTo(from) >= 0 && g.source != 'LLM suggestion',
            ),
          )
          .rows
          .where((r) => r['actual_id'] != r['guessed_id'])
          .toList()
        ..sort((a, b) => (b['count'] as int).compareTo(a['count'] as int));
  final revisions = <Record>[];
  final revisionLogs = <String, List<Record>>{};
  for (final a in current.attempts) {
    if (a['revision_id'] case final String id) {
      revisionLogs.putIfAbsent(id, () => []).add(a);
    }
  }
  for (final revision in current.data['revisions']!) {
    final date = revision['scheduled_day'] as String;
    final id = revision['id'] as String;
    final history = revisionLogs[id] ?? [];
    if (date.compareTo(through) > 0 ||
        (date.compareTo(from) < 0 &&
            !history.any((a) => attemptDay(a)!.compareTo(from) >= 0))) {
      continue;
    }
    revisions.add(
      withSample(
        {
          'scheduled_day': date,
          'logged': history.length,
          'targets': (revision['items'] as List).length,
          'unaided': history.where(solvedUnaided).length,
          'with_hints': history
              .where(
                (a) =>
                    a['result'] == 'solved_with_hints' ||
                    (nonnegative(a['hints']) ?? 0) > 0,
              )
              .length,
          'slipped': [
            for (final a in history.where((a) => !solvedUnaided(a)))
              current.name(
                (a['revision_node'] ?? a['subpattern_id']) as String,
              ),
          ],
        },
        history.length,
        'revision attempt',
      ),
    );
  }

  final due = <Record>[];
  var overdue = 0;
  for (final history in current.problemHistory.values) {
    final next = reviewSchedule(history, through);
    if (next == null) continue;
    if (next.dueOn.compareTo(sunday) < 0) {
      overdue++;
    } else if (next.dueOn.compareTo(shiftDay(sunday, 6)) <= 0) {
      final problem = current.problemIndex[history.last['problem_id']];
      if (problem != null) {
        due.add({
          'problem_id': problem['id'],
          'title': problem['title'],
          'due_on': next.dueOn,
        });
      }
    }
  }
  due.sort((a, b) {
    final date = (a['due_on'] as String).compareTo(b['due_on'] as String);
    return date != 0
        ? date
        : (a['problem_id'] as String).compareTo(b['problem_id'] as String);
  });
  final settings = current.data['daily_settings']!
      .where((r) => r['id'] == 'practice')
      .firstOrNull;
  final activeSheet = settings?['active_sheet'];
  final focus = rankRevisionNodes(
    nodes: current.nodes.where((n) => n['kind'] == 'subpattern'),
    index: current.index,
    today: through,
    sheetItems: current.data['sheet_items']!.where(
      (i) => i['sheet_id'] == activeSheet,
    ),
    problems: current.problemIndex,
    drills: current.drills,
    attempts: current.attempts,
  ).take(3);
  final payload = {
    'version': 1,
    'period_start': from,
    'period_end': through,
    'summary': current.volumeFor(from, through),
    'improved': change.where((r) => (r['delta'] as double) > 0).toList(),
    'slipped': change.reversed
        .where((r) => (r['delta'] as double) < 0)
        .toList(),
    'recognition': trend,
    'blind_recognition': current.coldRecognitionFor(from: from).rows.single,
    'mistakes': current
        .mistakesFor(period, perNode: false)
        .rows
        .take(3)
        .toList(),
    'confusions': confusions,
    'revision_results': revisions,
    'due_next_week': due,
    'overdue': overdue,
    'suggested_focus': [
      for (final (node, score) in focus)
        withSample(
          {'node_id': node['id'], 'name': node['name'], 'score': score},
          (current.index.byNode[node['id']] ?? [])
              .where((a) => daysSince(a, through) <= 90)
              .length,
          'recent attempt',
        ),
    ],
    'sheets': current.sheets.rows.where((r) => r['section'] == '').toList(),
  };
  return WeeklyReport(sunday, payload, reportMarkdown(payload));
}

String reportMarkdown(Record data) {
  final summary = data['summary'] as Record;
  final blind = data['blind_recognition'] as Record;
  final markdown = StringBuffer(
    '# Weekly report · ${data['period_start']} to ${data['period_end']}\n',
  );
  String sample(Record row) =>
      sampleWarning(row) == null ? '' : ' · ${sampleWarning(row)}';
  String time(Object? seconds) =>
      seconds is num ? '${seconds.toStringAsFixed(1)} s' : 'No times recorded';
  String text(Object? value) => (value ?? '')
      .toString()
      .replaceAll(RegExp(r'\s+'), ' ')
      .replaceAllMapped(RegExp(r'[\\`*_\[\]<>]'), (m) => '\\${m[0]}');
  void section(String title, Iterable<String> entries, String empty) {
    markdown.writeln('\n## $title\n');
    if (entries.isEmpty) {
      markdown.writeln(empty);
      return;
    }
    for (final entry in entries) {
      markdown.writeln('- $entry');
    }
  }

  Iterable<Record> rows(String key) => (data[key] as List).cast<Record>();
  section('Summary', [
    '${summary['days_active']} ${summary['days_active'] == 1 ? 'day' : 'days'} active · '
        '${summary['problems_solved']} solved '
        '(${summary['new']} new, ${summary['resurfaced']} resurfaced)${sample(summary)}',
  ], '');
  for (final (key, title) in [
    ('improved', 'Patterns improved'),
    ('slipped', 'Patterns slipped'),
  ]) {
    section(
      title,
      rows(key).map(
        (r) =>
            '${text(r['name'])} · '
            '${((r['delta'] as num) * 100).toStringAsFixed(1)} percentage points'
            '${sample(r)}${(r['previous_samples'] as int) < 5 ? ' · ${r['previous_samples']} recent attempts in previous period' : ''}',
      ),
      'No comparable patterns changed.',
    );
  }
  section('Recognition', [
    '${blind['correct']} of ${blind['eligible']} unseen medium problems correct within two minutes${sample(blind)}',
    for (final row in rows('recognition'))
      '${row['mode']} · ${time(row['previous_median_seconds'])} → '
          '${time(row['median_seconds'])}${sample(row)}'
          '${(row['previous_samples'] as int) < 5 ? ' · ${row['previous_samples']} timed attempts in previous period' : ''}',
  ], '');
  section(
    'Top mistakes',
    rows('mistakes').map(
      (r) =>
          '${text(r['category'])} · ${r['count']}${sample(r)} · ${text(r['example'])}',
    ),
    'No mistakes logged.',
  );
  section(
    'Confusable patterns',
    rows('confusions').map(
      (r) =>
          '${text(r['actual'])} was guessed as ${text(r['guessed'])} · ${r['count']}${sample(r)}',
    ),
    'No incorrect guesses logged.',
  );
  section(
    'Revision results',
    rows('revision_results').map(
      (r) =>
          '${r['scheduled_day']} · ${r['logged']} of ${r['targets']} logged · '
          '${r['unaided']} unaided · ${r['with_hints']} with hints${sample(r)}'
          '${(r['slipped'] as List).isEmpty ? '' : ' · Practice again: ${(r['slipped'] as List).map(text).join(', ')}'}',
    ),
    'No revision results for this period.',
  );
  section('Reviews next week', [
    if ((data['overdue'] as int) > 0) '${data['overdue']} already overdue',
    for (final r in rows('due_next_week'))
      '${r['due_on']} · ${text(r['title'])}',
  ], 'No scheduled reviews.');
  section(
    'Suggested focus',
    rows('suggested_focus').map((r) => '${text(r['name'])}${sample(r)}'),
    'Record practice or select an active sheet to get focus suggestions.',
  );
  section(
    'Sheet progress',
    rows('sheets').map(
      (r) =>
          '${text(r['name'])} · ${r['solved']} of ${r['total']} solved${sample(r)}',
    ),
    'No sheets.',
  );
  return markdown.toString();
}
