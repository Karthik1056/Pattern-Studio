import 'dart:math';

import 'paste.dart';
import 'practice_selection.dart';
import 'reviews.dart';
import 'sheet_data.dart';

const analyticsBuckets = [
  'problems',
  'attempts',
  'sheets',
  'sheet_items',
  'daily_settings',
  'recognition_drills',
  'revisions',
];

class AnalyticsTable {
  const AnalyticsTable(this.title, this.columns, this.rows);

  final String title;
  final Map<String, String> columns;
  final List<Record> rows;

  String csv() => csvRows([
    [...columns.keys, 'sample_size', 'sample_unit'],
    for (final row in rows)
      [
        for (final key in columns.keys) row[key],
        row['samples'],
        row['sample_unit'],
      ],
  ]);
}

String csvRows(Iterable<Iterable<Object?>> rows) {
  String cell(Object? value) {
    var string = value?.toString() ?? '';
    if (value is String && RegExp(r'^\s*[=+@\-]|^[\t\r\n]').hasMatch(string)) {
      string = "'$string";
    }
    return '"${string.replaceAll('"', '""')}"';
  }

  return rows.map((row) => row.map(cell).join(',')).join('\r\n') + '\r\n';
}

Record withSample(Record row, int samples, [String unit = 'attempt']) => {
  ...row,
  'samples': samples,
  'sample_unit': unit,
};

String? sampleWarning(Record row) {
  final count = row['samples'];
  if (count is! int || count >= 5) return null;
  final unit = row['sample_unit'] as String? ?? 'attempt';
  return 'Based on $count $unit${count == 1 ? '' : 's'}';
}

double? median(Iterable<num> values) {
  final ranked = values.toList()..sort();
  if (ranked.isEmpty) return null;
  final mid = ranked.length ~/ 2;
  return ranked.length.isOdd
      ? ranked[mid].toDouble()
      : (ranked[mid - 1] + ranked[mid]) / 2;
}

double? ratio(int numerator, int denominator) =>
    denominator == 0 ? null : numerator / denominator;

int? nonnegative(Object? value) => value is int && value >= 0 ? value : null;

String recognitionMode(Record attempt) {
  if (attempt['recognition_mode'] == 'blind') return 'Blind';
  if (attempt['recognition_mode'] == 'resurface' ||
      ['review', 'revision_resurface'].contains(attempt['context'])) {
    return 'Resurface';
  }
  if ([
    'pattern_ladder',
    'daily_a',
    'daily_b',
    'sheet',
    'revision_fresh',
  ].contains(attempt['context'])) {
    return 'Guided';
  }
  return 'Unspecified';
}

List<Record> _byId(Iterable<Record> rows) =>
    rows.toList()
      ..sort((a, b) => (a['id'] as String).compareTo(b['id'] as String));

// A platform ID and URL can connect multiple local copies of the same problem.
Map<String, String> _problemIdentities(List<Record> problems) {
  final parents = {
    for (final p in problems) p['id'] as String: p['id'] as String,
  };
  String root(String id) {
    var cursor = id;
    while (parents[cursor] != cursor) {
      parents[cursor] = parents[parents[cursor]]!;
      cursor = parents[cursor]!;
    }
    return cursor;
  }

  final known = <String, String>{};
  for (final problem in problems) {
    final id = problem['id'] as String;
    for (final key in problemKeys(problem)) {
      final previous = known.putIfAbsent(key, () => id);
      final a = root(id), b = root(previous);
      if (a != b) {
        if (a.compareTo(b) < 0) {
          parents[b] = a;
        } else {
          parents[a] = b;
        }
      }
    }
  }
  return {for (final id in parents.keys) id: root(id)};
}

typedef Guess = ({String actual, String guessed, String day, String source});

class Analytics {
  Analytics({
    required this.asOf,
    required Iterable<Record> nodes,
    required Map<String, Iterable<Record>> data,
  }) : nodes = _byId(nodes),
       data = {
         for (final key in analyticsBuckets) key: _byId(data[key] ?? []),
       } {
    if (!validLocalDay(asOf))
      throw const FormatException('Use a date in YYYY-MM-DD format.');
  }

  final String asOf;
  final List<Record> nodes;
  final Map<String, List<Record>> data;
  late final nodeIndex = {for (final n in nodes) n['id'] as String: n};
  late final problems = data['problems']!;
  late final problemIndex = {for (final p in problems) p['id'] as String: p};
  late final identities = _problemIdentities(problems);
  late final attempts =
      data['attempts']!.where((a) {
        final day = attemptDay(a);
        return day != null && day.compareTo(asOf) <= 0;
      }).toList()..sort((a, b) {
        final day = attemptDay(a)!.compareTo(attemptDay(b)!);
        if (day != 0) return day;
        final time = (recordTime(a, 'created_at') ?? DateTime.utc(0)).compareTo(
          recordTime(b, 'created_at') ?? DateTime.utc(0),
        );
        return time != 0
            ? time
            : (a['id'] as String).compareTo(b['id'] as String);
      });
  late final index = PracticeHistory(problems, attempts);
  late final problemHistory = _problemHistory();
  late final solved = {
    for (final a in attempts)
      if (countsAsSolved(a)) identity(a['problem_id'] as String),
  };
  late final drills = data['recognition_drills']!.where((drill) {
    final day = drill['answered_day'] ?? drill['day'];
    return drill['picked'] is int &&
        validLocalDay(day) &&
        (day as String).compareTo(asOf) <= 0;
  }).toList();
  late final guesses = _guesses().toList();

  String identity(String id) => identities[id] ?? id;
  String name(String id) => nodeIndex[id]?['name'] as String? ?? id;
  String? domain(String id) {
    final node = nodeIndex[id];
    if (node == null) return null;
    if (node['kind'] == 'domain') return id;
    final parent = node['parent_id'];
    return parent is String ? domain(parent) : null;
  }

  Map<String, List<Record>> _problemHistory() {
    final result = <String, List<Record>>{};
    for (final a in attempts) {
      result.putIfAbsent(identity(a['problem_id'] as String), () => []).add(a);
    }
    return result;
  }

  Iterable<Guess> _guesses() sync* {
    for (final a in attempts) {
      final actual = a['subpattern_id'] as String;
      final day = attemptDay(a)!;
      final guess = a['guessed_node_id'];
      if (a['surprise_id'] != null && guess is String) {
        yield (actual: actual, guessed: guess, day: day, source: 'Surprise');
      }
      final suggestion = a['suggested_node_id'];
      if (a['label_suggestion_source'] == 'llm' && suggestion is String) {
        yield (
          actual: actual,
          guessed: suggestion,
          day: day,
          source: 'LLM suggestion',
        );
      }
    }
    for (final drill in drills) {
      final options = (drill['choices'] as List).cast<Record>();
      final selected = drill['picked'] as int;
      if (selected < 0 || selected >= options.length) continue;
      final day = (drill['answered_day'] ?? drill['day']) as String;
      yield (
        actual: options[selected]['node_id'] as String,
        guessed: drill['node_id'] as String,
        day: day,
        source: 'Drill',
      );
      final extra = drill['guesses'];
      if (extra is! Record) continue;
      for (final entry in extra.entries) {
        final position = int.tryParse(entry.key);
        final guess = entry.value;
        if (position == null ||
            position < 0 ||
            position >= options.length ||
            position == selected ||
            guess is! String)
          continue;
        yield (
          actual: options[position]['node_id'] as String,
          guessed: guess,
          day: day,
          source: 'Drill',
        );
      }
    }
  }

  late final activity = _activity();
  AnalyticsTable _activity() {
    final dates = <String, int>{};
    for (final row in attempts) {
      dates.update(attemptDay(row)!, (count) => count + 1, ifAbsent: () => 1);
    }
    final recent = [
      for (var offset = 83; offset >= 0; offset--) shiftDay(asOf, -offset),
    ];
    final days = {...dates.keys, ...recent}.toList()..sort();
    return AnalyticsTable(
      'Activity heatmap',
      const {'day': 'Date', 'attempts': 'Attempts'},
      [
        for (final day in days)
          withSample({
            'day': day,
            'attempts': dates[day] ?? 0,
          }, dates[day] ?? 0),
      ],
    );
  }

  late final strength = _strength();
  AnalyticsTable _strength() {
    final scores = <String, (double? score, int recent, int? age)>{};
    final parents = <String, (double total, double weight, int samples)>{};
    for (final node in nodes.where((n) => n['kind'] == 'subpattern')) {
      final id = node['id'] as String;
      final history = index.byNode[id] ?? [];
      final age = history.isEmpty ? null : daysSince(history.last, asOf);
      final recent = history.where((a) => daysSince(a, asOf) <= 90).length;
      final score = patternStrength(history, asOf);
      scores[id] = (score, recent, age);
      if (score == null) continue;
      final weight = 1 / max(1, node['tier'] as int? ?? 1);
      for (final parent in {
        node['parent_id'] as String?,
        domain(id),
      }.nonNulls) {
        final (total, count, samples) = parents[parent] ?? (0.0, 0.0, 0);
        parents[parent] = (
          total + score * weight,
          count + weight,
          samples + recent,
        );
      }
    }
    return AnalyticsTable(
      'Pattern strength',
      const {
        'node_id': 'ID',
        'name': 'Pattern',
        'level': 'Level',
        'strength': 'Strength',
        'days_since_attempt': 'Days since attempt',
      },
      [
        for (final node in nodes)
          withSample(
            {
              'node_id': node['id'],
              'name': node['name'],
              'level': node['kind'],
              'strength':
                  scores[node['id']]?.$1 ??
                  (parents[node['id']] == null
                      ? null
                      : parents[node['id']]!.$1 / parents[node['id']]!.$2),
              'days_since_attempt': scores[node['id']]?.$3,
            },
            scores[node['id']]?.$2 ?? parents[node['id']]?.$3 ?? 0,
            'recent attempt',
          ),
      ],
    );
  }

  late final staleness = AnalyticsTable(
    'Staleness',
    strength.columns,
    strength.rows
        .where(
          (r) =>
              r['level'] == 'subpattern' &&
              (r['strength'] as double? ?? 0) > 0.4,
        )
        .toList()
      ..sort(
        (a, b) => (b['days_since_attempt'] as int).compareTo(
          a['days_since_attempt'] as int,
        ),
      ),
  );

  late final recognition = _recognition();
  AnalyticsTable _recognition() {
    final buckets = <(String week, String node, String mode), List<int>>{};
    for (final a in attempts) {
      final value = nonnegative(a['recognition_seconds']);
      if (value == null) continue;
      final week = weekStart(attemptDay(a)!);
      final mode = recognitionMode(a);
      for (final node in ['', a['subpattern_id'] as String]) {
        buckets.putIfAbsent((week, node, mode), () => []).add(value);
      }
    }
    return AnalyticsTable(
      'Recognition trend',
      const {
        'week': 'Week of',
        'node_id': 'ID',
        'name': 'Pattern',
        'mode': 'Practice mode',
        'median_seconds': 'Median seconds',
      },
      [
        for (final entry in buckets.entries)
          withSample({
            'week': entry.key.$1,
            'node_id': entry.key.$2,
            'name': entry.key.$2.isEmpty ? 'All patterns' : name(entry.key.$2),
            'mode': entry.key.$3,
            'median_seconds': median(entry.value),
          }, entry.value.length),
      ],
    );
  }

  String difficulty(Record a) =>
      nonEmpty(
        a['difficulty'] ?? problemIndex[a['problem_id']]?['difficulty'],
      )?.toLowerCase() ??
      'unknown';

  late final coldRecognition = coldRecognitionFor();
  AnalyticsTable coldRecognitionFor({String? from}) {
    final seen = <String>{};
    var eligible = 0, correct = 0, missingTime = 0;
    for (final a in attempts) {
      final first = seen.add(identity(a['problem_id'] as String));
      if (from != null && attemptDay(a)!.compareTo(from) < 0) continue;
      if (!first ||
          a['blind_id'] is! String ||
          recognitionMode(a) != 'Blind' ||
          a['guess_before_hint'] != true ||
          difficulty(a) != 'medium')
        continue;
      final seconds = nonnegative(a['recognition_seconds']);
      if (seconds == null) {
        missingTime++;
        continue;
      }
      eligible++;
      if (seconds <= 120 && a['guessed_node_id'] == a['subpattern_id'])
        correct++;
    }
    return AnalyticsTable(
      'Blind recognition',
      const {
        'correct': 'Correct within two minutes',
        'eligible': 'Unseen medium problems',
        'rate': 'Rate',
        'missing_time': 'Missing time',
      },
      [
        withSample(
          {
            'correct': correct,
            'eligible': eligible,
            'rate': ratio(correct, eligible),
            'missing_time': missingTime,
          },
          eligible,
          'timed attempt',
        ),
      ],
    );
  }

  AnalyticsTable confusionFor(Iterable<Guess> observations) {
    final counts = <(String, String), int>{};
    final actualTotals = <String, int>{};
    for (final guess in observations) {
      counts.update(
        (guess.actual, guess.guessed),
        (n) => n + 1,
        ifAbsent: () => 1,
      );
      actualTotals.update(guess.actual, (n) => n + 1, ifAbsent: () => 1);
    }
    final pairs = counts.keys.toList()
      ..sort((a, b) {
        final actual = a.$1.compareTo(b.$1);
        return actual != 0 ? actual : a.$2.compareTo(b.$2);
      });
    return AnalyticsTable(
      'Confusion matrix',
      const {
        'actual_id': 'Actual ID',
        'actual': 'Actual pattern',
        'guessed_id': 'Guessed ID',
        'guessed': 'Guessed pattern',
        'count': 'Count',
      },
      [
        for (final pair in pairs)
          withSample(
            {
              'actual_id': pair.$1,
              'actual': name(pair.$1),
              'guessed_id': pair.$2,
              'guessed': name(pair.$2),
              'count': counts[pair],
            },
            actualTotals[pair.$1]!,
            'guess',
          ),
      ],
    );
  }

  late final confusion = confusionFor(guesses);
  late final accuracy = _accuracy();
  AnalyticsTable _accuracy() {
    final counts = <String, (int total, int correct)>{};
    for (final guess in guesses.where((g) => g.source != 'LLM suggestion')) {
      final (total, correct) = counts[guess.actual] ?? (0, 0);
      counts[guess.actual] = (
        total + 1,
        correct + (guess.actual == guess.guessed ? 1 : 0),
      );
    }
    return AnalyticsTable(
      'Guess accuracy',
      const {
        'node_id': 'ID',
        'name': 'Pattern',
        'correct': 'Correct',
        'rate': 'Rate',
      },
      [
        for (final id in counts.keys.toList()..sort())
          withSample(
            {
              'node_id': id,
              'name': name(id),
              'correct': counts[id]!.$2,
              'rate': ratio(counts[id]!.$2, counts[id]!.$1),
            },
            counts[id]!.$1,
            'guess',
          ),
      ],
    );
  }

  late final relapse = _relapse();
  AnalyticsTable _relapse() {
    final counts = <String, (int total, int failures)>{};
    for (final history in problemHistory.values) {
      var priorSuccess = false;
      for (final a in history) {
        if (priorSuccess &&
            (countsAsSolved(a) || failedResults.contains(a['result']))) {
          final id = a['subpattern_id'] as String;
          final (total, failures) = counts[id] ?? (0, 0);
          counts[id] = (
            total + 1,
            failures + (failedResults.contains(a['result']) ? 1 : 0),
          );
        }
        priorSuccess |= solvedUnaided(a);
      }
    }
    return AnalyticsTable(
      'Relapse rate',
      const {
        'node_id': 'ID',
        'name': 'Pattern',
        'failed': 'Failed reviews',
        'rate': 'Rate',
      },
      [
        for (final id in counts.keys.toList()..sort())
          withSample(
            {
              'node_id': id,
              'name': name(id),
              'failed': counts[id]!.$2,
              'rate': ratio(counts[id]!.$2, counts[id]!.$1),
            },
            counts[id]!.$1,
            'review',
          ),
      ],
    );
  }

  late final solveTime = _solveTime();
  AnalyticsTable _solveTime() {
    final buckets = <(String, String), List<int>>{};
    for (final a in attempts) {
      final time = nonnegative(a['solve_seconds']);
      if (time == null || time == 0) continue;
      buckets
          .putIfAbsent((a['subpattern_id'] as String, difficulty(a)), () => [])
          .add(time);
    }
    return AnalyticsTable(
      'Time per problem',
      const {
        'node_id': 'ID',
        'name': 'Pattern',
        'difficulty': 'Difficulty',
        'median_minutes': 'Median minutes',
      },
      [
        for (final entry in buckets.entries)
          withSample({
            'node_id': entry.key.$1,
            'name': name(entry.key.$1),
            'difficulty': entry.key.$2,
            'median_minutes': median(entry.value)! / 60,
          }, entry.value.length),
      ],
    );
  }

  late final habits = _habits();
  AnalyticsTable _habits() => AnalyticsTable(
    'Practice habits',
    const {
      'node_id': 'ID',
      'name': 'Pattern',
      'brute_first_rate': 'Brute-first rate',
      'mean_hints': 'Mean hint level',
      'brute_samples': 'Brute-first sample',
      'hint_samples': 'Hint-level sample',
    },
    [
      for (final id in index.byNode.keys.toList()..sort())
        _habit(id, index.byNode[id]!),
    ],
  );

  Record _habit(String id, List<Record> history) {
    final brute = history
        .map((a) => a['brute_first'])
        .whereType<bool>()
        .toList();
    final hints = history.map((a) => nonnegative(a['hints'])).nonNulls.toList();
    return withSample({
      'node_id': id,
      'name': name(id),
      'brute_first_rate': ratio(brute.where((v) => v).length, brute.length),
      'mean_hints': hints.isEmpty
          ? null
          : hints.reduce((a, b) => a + b) / hints.length,
      'brute_samples': brute.length,
      'hint_samples': hints.length,
    }, min(brute.length, hints.length));
  }

  AnalyticsTable mistakesFor(Iterable<Record> history, {bool perNode = true}) {
    final counts = <(String, String), (int, String)>{};
    final samples = <String, int>{};
    for (final a in history) {
      final node = perNode ? a['subpattern_id'] as String : '';
      samples.update(node, (n) => n + 1, ifAbsent: () => 1);
      for (final mistake
          in (a['mistakes'] as List? ?? []).whereType<Record>()) {
        final category = mistake['category'] as String;
        final (count, last) = counts[(node, category)] ?? (0, '');
        counts[(node, category)] = (
          count + 1,
          nonEmpty(mistake['text']) ?? last,
        );
      }
    }
    return AnalyticsTable(
      'Mistake frequency',
      const {
        'node_id': 'ID',
        'name': 'Pattern',
        'category': 'Category',
        'count': 'Mistakes',
        'example': 'Example from notes',
      },
      [
        for (final entry in counts.entries)
          withSample({
            'node_id': entry.key.$1,
            'name': name(entry.key.$1),
            'category': entry.key.$2,
            'count': entry.value.$1,
            'example': entry.value.$2,
          }, samples[entry.key.$1]!),
      ]..sort((a, b) {
        final count = (b['count'] as int).compareTo(a['count'] as int);
        if (count != 0) return count;
        final category = (a['category'] as String).compareTo(
          b['category'] as String,
        );
        return category != 0
            ? category
            : (a['node_id'] as String).compareTo(b['node_id'] as String);
      }),
    );
  }

  late final mistakes = mistakesFor(attempts);
  late final coverage = _coverage();
  AnalyticsTable _coverage() {
    final totals = <String, (int active, int solved)>{};
    for (final node in nodes.where(
      (n) => n['kind'] == 'subpattern' && n['active'] == true,
    )) {
      final id = node['id'] as String;
      final root = domain(id);
      if (root == null) continue;
      final (active, solved) = totals[root] ?? (0, 0);
      totals[root] = (
        active + 1,
        solved + ((index.byNode[id] ?? []).any(countsAsSolved) ? 1 : 0),
      );
    }
    return AnalyticsTable(
      'Pattern coverage',
      const {
        'node_id': 'ID',
        'name': 'Domain',
        'solved': 'Practiced',
        'total': 'Active',
        'rate': 'Rate',
      },
      [
        for (final entry in totals.entries)
          withSample(
            {
              'node_id': entry.key,
              'name': name(entry.key),
              'solved': entry.value.$2,
              'total': entry.value.$1,
              'rate': ratio(entry.value.$2, entry.value.$1),
            },
            entry.value.$1,
            'active sub-pattern',
          ),
      ],
    );
  }

  late final sheets = _sheetProgress();
  AnalyticsTable _sheetProgress() {
    final totals = <(String, String, String), (int, int)>{
      for (final sheet in data['sheets']!)
        (sheet['id'] as String, '', ''): (0, 0),
    };
    for (final item in data['sheet_items']!) {
      final id = item['sheet_id'] as String;
      final section = item['section'] as String;
      final topic = nonEmpty(item['subsection']);
      final completed = solved.contains(identity(item['problem_id'] as String));
      for (final key in {
        (id, '', ''),
        (id, section, ''),
        if (topic != null) (id, section, topic),
      }) {
        final (total, done) = totals[key] ?? (0, 0);
        totals[key] = (total + 1, done + (completed ? 1 : 0));
      }
    }
    final names = {
      for (final sheet in data['sheets']!) sheet['id']: sheet['name'],
    };
    return AnalyticsTable(
      'Sheet progress',
      const {
        'sheet_id': 'Sheet ID',
        'name': 'Sheet',
        'section': 'Section',
        'topic': 'Topic',
        'solved': 'Solved',
        'total': 'Total',
        'rate': 'Rate',
      },
      [
        for (final entry in totals.entries)
          withSample(
            {
              'sheet_id': entry.key.$1,
              'name': names[entry.key.$1] ?? entry.key.$1,
              'section': entry.key.$2,
              'topic': entry.key.$3,
              'solved': entry.value.$2,
              'total': entry.value.$1,
              'rate': ratio(entry.value.$2, entry.value.$1),
            },
            entry.value.$1,
            'sheet item',
          ),
      ],
    );
  }

  Record volumeFor(String from, String through) {
    final active = <String>{};
    final priorSolves = <String>{};
    final periodSolves = <String>{};
    var logs = 0;
    for (final a in attempts) {
      final day = attemptDay(a)!;
      if (day.compareTo(through) > 0) break;
      final inPeriod = day.compareTo(from) >= 0;
      if (inPeriod) {
        active.add(day);
        logs++;
      }
      if (!countsAsSolved(a)) continue;
      final id = identity(a['problem_id'] as String);
      (inPeriod ? periodSolves : priorSolves).add(id);
    }
    final resurfaced = periodSolves.where(priorSolves.contains).length;
    return withSample({
      'week': from,
      'days_active': active.length,
      'problems_solved': periodSolves.length,
      'new': periodSolves.length - resurfaced,
      'resurfaced': resurfaced,
    }, logs);
  }

  late final volume = AnalyticsTable(
    'Weekly volume',
    const {
      'week': 'Week of',
      'days_active': 'Days active',
      'problems_solved': 'Problems solved',
      'new': 'New',
      'resurfaced': 'Resurfaced',
    },
    [
      for (final week in attempts.map((a) => weekStart(attemptDay(a)!)).toSet())
        volumeFor(week, shiftDay(week, 6)),
    ],
  );

  late final tables = <String, AnalyticsTable>{
    'activity': activity,
    'strength': strength,
    'recognition': recognition,
    'cold': coldRecognition,
    'confusion': confusion,
    'accuracy': accuracy,
    'relapse': relapse,
    'time': solveTime,
    'habits': habits,
    'mistakes': mistakes,
    'coverage': coverage,
    'sheets': sheets,
    'staleness': staleness,
    'volume': volume,
  };
}
