import 'daily.dart';
import 'paste.dart';
import 'practice_selection.dart';
import 'reviews.dart';
import 'sheet_data.dart';
import 'store.dart' show newId;

const weekdays = [
  'Monday',
  'Tuesday',
  'Wednesday',
  'Thursday',
  'Friday',
  'Saturday',
  'Sunday',
];

class WeeklyRevision {
  const WeeklyRevision(this.practice);

  final DailyPractice practice;

  int get weekday => practice.settings['revision_weekday'] as int;
  String get weekdayName => weekdays[weekday - 1];
  bool get needsSession {
    final today = practice.today;
    return DateTime.parse(today).weekday >= weekday &&
        practice.store.get('revisions', weekStart(today)) == null;
  }

  List<Record> get sessions =>
      practice.store.entries('revisions').toList()
        ..sort((a, b) => (b['id'] as String).compareTo(a['id'] as String));

  Future<Record?> openWeek() => practice.store.write(() async {
    final store = practice.store;
    final today = practice.today;
    final week = weekStart(today);
    final saved = store.get('revisions', week);
    if (saved != null) return saved;
    final scheduled = shiftDay(week, weekday - 1);
    if (today.compareTo(scheduled) < 0) return null;

    final index = practice.history;
    final sheet = practice.settings['active_sheet'] as String?;
    final nodes = store.subpatterns.where((n) => n['active'] == true).toList()
      ..sort((a, b) => (a['id'] as String).compareTo(b['id'] as String));
    final ranked = rankRevisionNodes(
      nodes: store.subpatterns,
      index: index,
      today: today,
      sheetItems: sheet == null ? const [] : practice.sheetItems(sheet),
      problems: {
        for (final p in store.entries('problems')) p['id'] as String: p,
      },
      drills: store.entries('recognition_drills'),
      attempts: store.entries('attempts'),
    );
    final fallback = nodes.where((n) => n['track'] == 'core').toList()
      ..shuffle(practice.random);
    final picked = <String>{};
    final domains = <String, int>{};
    for (final node in [...ranked.map((entry) => entry.$1), ...fallback]) {
      if (picked.length == 5) break;
      final id = node['id'] as String;
      final domain = (node['parent_id'] as String).split('.').first;
      final count = domains[domain] ?? 0;
      if (count < 2 && picked.add(id)) domains[domain] = count + 1;
    }
    if (picked.isEmpty) return null;

    final items = _targets(picked, index, today);
    final revision = {'id': week, 'scheduled_day': scheduled, 'items': items};
    await store.commit([store.row('revisions', week, revision)]);
    return revision;
  });

  List<Record> _targets(
    Set<String> nodes,
    PracticeHistory index,
    String today,
  ) {
    final store = practice.store;
    final recentlyShown = <String>{};
    void markShown(String id, String day) {
      if (dayDifference(today, day) >= 14) return;
      recentlyShown.add(id);
      final problem = store.get('problems', id);
      if (problem != null) recentlyShown.addAll(problemKeys(problem));
    }

    for (final event in store.entries('surprise_events')) {
      markShown(event['problem_id'] as String, event['day'] as String);
    }
    for (final revision in sessions) {
      for (final target in (revision['items'] as List).cast<Record>()) {
        if (target['problem_id'] case final String id) {
          markShown(id, revision['scheduled_day'] as String);
        }
      }
    }

    final candidates =
        <({Record problem, String node, int confidence, int age})>[];
    for (final problem
        in store.entries('problems').where(hasProblemStatement)) {
      final attempts = index.forProblem(problem);
      if (attempts.isEmpty || !attempts.any(countsAsSolved)) continue;
      final latest = attempts.first;
      final id = problem['id'] as String;
      final node = latest['subpattern_id'] as String;
      final age = daysSince(latest, today);
      if (nodes.contains(node) &&
          age >= 14 &&
          !recentlyShown.contains(id) &&
          !problemKeys(problem).any(recentlyShown.contains)) {
        final confidence = attempts
            .map((a) => a['confidence'])
            .whereType<int>()
            .firstOrNull;
        candidates.add((
          problem: problem,
          node: node,
          confidence: confidence ?? 3,
          age: age,
        ));
      }
    }
    candidates.sort((a, b) {
      final rating = a.confidence.compareTo(b.confidence);
      if (rating != 0) return rating;
      final age = b.age.compareTo(a.age);
      return age != 0
          ? age
          : (a.problem['id'] as String).compareTo(b.problem['id'] as String);
    });
    final assigned = <String>{};
    return [
      for (final node in nodes)
        _target(
          node,
          candidates.where((p) => p.node == node).map((p) => p.problem),
          assigned,
        ),
    ];
  }

  Record _target(
    String node,
    Iterable<Record> candidates,
    Set<String> assigned,
  ) {
    final problem = candidates
        .where((p) => !problemKeys(p).any(assigned.contains))
        .firstOrNull;
    if (problem != null) assigned.addAll(problemKeys(problem));
    return {
      'node_id': node,
      'mode': problem == null ? 'fresh' : 'resurface',
      'problem_id': problem?['id'],
    };
  }

  String prompt(Iterable<String> nodes) =>
      '${practice.store.prompt('T5').replaceAll('{{list_of_subpatterns}}', nodes.map(practice.nodeName).join(', '))}'
      '\n\nStart each problem with TITLE: followed by its title, then DESCRIPTION: '
      'on its own line followed by the full statement.';

  Future<void> importFresh(
    String week,
    String node,
    String raw,
  ) => practice.store.write(() async {
    final store = practice.store;
    final saved = store.get('revisions', week);
    if (saved == null || !store.revisionOpen(saved, practice.today)) {
      throw const FormatException('This revision session has closed.');
    }
    final items = (saved['items'] as List).cast<Record>();
    final target = items.where((item) => item['node_id'] == node).firstOrNull;
    if (target == null || target['mode'] != 'fresh') {
      throw const FormatException(
        'This target already has an assigned problem.',
      );
    }
    if (target['problem_id'] != null) return;
    final lines = raw.trim().split(RegExp(r'\r?\n'));
    final title = lines.first
        .replaceFirst(RegExp(r'^(?:#+\s*|TITLE:\s*)', caseSensitive: false), '')
        .trim();
    final statement = lines
        .skip(1)
        .join('\n')
        .trim()
        .replaceFirst(RegExp(r'^DESCRIPTION:\s*', caseSensitive: false), '');
    if (title.isEmpty || statement.isEmpty) {
      throw const FormatException(
        'Paste the title on the first line and the statement below it.',
      );
    }
    final id = newId();
    final problem = {
      'id': id,
      'title': title,
      'statement': statement,
      'source': 'generated',
      'target_subpattern_id': node,
    };
    await store.commit([
      store.row('problems', id, problem),
      store.row('jobs', id, {
        'id': id,
        'origin': 'revision_paste',
        'raw': raw,
        'imported': 1,
      }),
      store.row('revisions', week, {
        ...saved,
        'items': [
          for (final item in items)
            if (item == target) {...target, 'problem_id': id} else item,
        ],
      }),
    ]);
  });
}
