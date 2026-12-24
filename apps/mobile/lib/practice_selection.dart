import 'dart:math';

import 'paste.dart';
import 'sheet_data.dart';

String localDay(DateTime date) => DateTime.utc(
  date.year,
  date.month,
  date.day,
).toIso8601String().substring(0, 10);

String shiftDay(String day, int days) =>
    localDay(DateTime.parse('${day}T00:00:00Z').add(Duration(days: days)));

int dayDifference(String after, String before) => DateTime.parse(
  '${after}T00:00:00Z',
).difference(DateTime.parse('${before}T00:00:00Z')).inDays;

DateTime? recordTime(Record row, String key) =>
    DateTime.tryParse(nonEmpty(row[key]) ?? '');

bool validLocalDay(Object? value) {
  if (value is! String || value.length != 10) return false;
  final date = DateTime.tryParse('${value}T00:00:00Z');
  return date != null && localDay(date) == value;
}

String? attemptDay(Record attempt) {
  final stored = attempt['local_day'];
  if (validLocalDay(stored)) return stored as String;
  final time = recordTime(attempt, 'created_at');
  return time == null ? null : localDay(time.toLocal());
}

int daysSince(Record attempt, String today) =>
    max(0, dayDifference(today, attemptDay(attempt) ?? today));

bool countsAsSolved(Record attempt) =>
    ['solved', 'solved_with_hints'].contains(attempt['result']);

class PracticeHistory {
  PracticeHistory(Iterable<Record> problems, Iterable<Record> attempts) {
    final problemKeysById = {for (final p in problems) p['id']: problemKeys(p)};
    for (final attempt in attempts) {
      final id = attempt['problem_id'] as String;
      byProblem.putIfAbsent(id, () => []).add(attempt);
      byNode
          .putIfAbsent(attempt['subpattern_id'] as String, () => [])
          .add(attempt);
      for (final key in problemKeysById[id] ?? <String>{}) {
        _byIdentity.putIfAbsent(key, () => []).add(attempt);
      }
    }
  }

  final byProblem = <String, List<Record>>{};
  final byNode = <String, List<Record>>{};
  final _byIdentity = <String, List<Record>>{};

  List<Record> forProblem(Record problem) =>
      <Record>{
        ...?byProblem[problem['id']],
        for (final key in problemKeys(problem)) ...?_byIdentity[key],
      }.toList()..sort(
        (a, b) =>
            (b['created_at'] as String).compareTo(a['created_at'] as String),
      );

  bool isSolved(Record problem) => forProblem(problem).any(countsAsSolved);
}

String? sheetPatternFor(
  Record item,
  Record problem,
  PracticeHistory index,
  Iterable<Record> subpatterns,
) {
  final attempts = index.forProblem(problem);
  if (attempts.isNotEmpty) return attempts.first['subpattern_id'] as String;
  final curated = (item['pattern_ids'] as List).firstOrNull;
  if (curated is String) return curated;
  final keys = problemKeys(problem);
  if (keys.isEmpty) return null;
  final candidates = subpatterns
      .where(
        (node) => (node['canonical'] as List? ?? []).cast<Record>().any(
          (ref) =>
              ref['verified'] == true && problemKeys(ref).any(keys.contains),
        ),
      )
      .take(2)
      .toList();
  return candidates.length == 1 ? candidates.single['id'] as String : null;
}

double? patternStrength(List<Record> history, String today) {
  if (history.isEmpty) return null;
  var total = 0.0;
  var solved = 0.0;
  var confidence = 0.0;
  var confidenceWeight = 0.0;
  var recognized = 0.0;
  var recognitionWeight = 0.0;
  var volume = 0;
  var latest = double.infinity;
  for (final attempt in history) {
    final days = daysSince(attempt, today);
    latest = min(latest, days.toDouble());
    if (days > 90) continue;
    final weight = pow(0.5, days / 30).toDouble();
    total += weight;
    volume++;
    if (attempt['result'] == 'solved' && (attempt['hints'] ?? 0) == 0) {
      solved += weight;
    }
    if (attempt['confidence'] case final int value) {
      confidence += weight * (value.clamp(1, 5) / 5);
      confidenceWeight += weight;
    }
    if (attempt['recognition_seconds'] case final int value) {
      if (value <= 120) recognized += weight;
      recognitionWeight += weight;
    }
  }
  double ratio(double numerator, double denominator) =>
      denominator == 0 ? 0 : numerator / denominator;
  return min(volume / 6, 1) *
          (0.35 * ratio(solved, total) +
              0.25 * ratio(confidence, confidenceWeight) +
              0.25 * ratio(recognized, recognitionWeight)) +
      0.15 * exp(-latest / 45);
}

double weakness(PracticeHistory history, String? node, String today) =>
    1 - (patternStrength(history.byNode[node] ?? [], today) ?? 0.5);

T? weightedPick<T>(List<(T, double)> choices, Random random) {
  if (choices.isEmpty) return null;
  final total = choices.fold(0.0, (sum, option) => sum + option.$2);
  var remaining = random.nextDouble() * total;
  for (final (option, weight) in choices) {
    remaining -= weight;
    if (remaining < 0) return option;
  }
  return choices.last.$1;
}

const masteryGoal = 5;

int distinctSolvedCount(PracticeHistory history, String nodeId) => {
  for (final attempt in history.byNode[nodeId] ?? const <Record>[])
    if (countsAsSolved(attempt)) attempt['problem_id'] as String,
}.length;

({String node, int solved, String reason})? activeMasteryNode({
  required Iterable<Record> eligible,
  required PracticeHistory history,
  required Iterable<Record> dailyCards,
  required String today,
  int goal = masteryGoal,
}) {
  final eligibleIds = {for (final node in eligible) node['id'] as String};
  final latestActivity = <String, String>{};
  void touch(String? nodeId, String? timestamp) {
    if (nodeId == null || !eligibleIds.contains(nodeId)) return;
    if (timestamp == null || timestamp.isEmpty) return;
    final previous = latestActivity[nodeId];
    if (previous == null || timestamp.compareTo(previous) > 0) {
      latestActivity[nodeId] = timestamp;
    }
  }

  for (final card in dailyCards) {
    final day = card['id'] as String?;
    if (day == null || dayDifference(today, day) < 0) continue;
    final slotA = (card['items'] as Record?)?['A'] as Record?;
    if (slotA != null && slotA['started_at'] is String) {
      touch(slotA['node_id'] as String?, slotA['started_at'] as String);
    }
  }
  for (final entry in history.byNode.entries) {
    for (final attempt in entry.value) {
      touch(entry.key, attempt['created_at'] as String?);
    }
  }

  final active =
      latestActivity.entries
          .map((e) => (node: e.key, at: e.value, solved: distinctSolvedCount(history, e.key)))
          .where((e) => e.solved < goal)
          .toList()
        ..sort((a, b) => b.at.compareTo(a.at));
  final current = active.firstOrNull;
  if (current == null) return null;
  return (
    node: current.node,
    solved: current.solved,
    reason: 'Mastering this sub-pattern (${current.solved}/$goal problems solved).',
  );
}

({String node, String reason})? choosePattern({
  required Iterable<Record> eligible,
  required Set<String> recent,
  required PracticeHistory history,
  required Map<String, double> coverageGaps,
  required String today,
  required Random random,
  String? focus,
}) {
  final candidates = <(({String node, String reason}), double)>[];
  for (final node in eligible) {
    final id = node['id'] as String;
    if (recent.contains(id)) continue;
    if (id == focus) return (node: id, reason: 'Matches your pattern focus.');
    final attempts = history.byNode[id] ?? [];
    final age = attempts.isEmpty
        ? 60
        : attempts.map((a) => daysSince(a, today)).reduce(min);
    final ready = (node['prerequisites'] as List).every(
      (other) =>
          (patternStrength(history.byNode[other] ?? [], today) ?? 0) >= 0.5,
    );
    final gap = coverageGaps[id] ?? 1;
    final score =
        0.4 * weakness(history, id, today) +
        0.2 * min(age, 60) / 60 +
        0.15 * gap +
        0.15 * (ready ? 1 : 0.2) +
        0.10 * (attempts.isEmpty ? 1 : 0);
    final reason = attempts.isEmpty
        ? 'You haven’t practiced this sub-pattern yet.'
        : age >= 14
        ? 'Last practiced $age days ago.'
        : 'Selected from your practice history and remaining ladder slots.';
    candidates.add(((node: id, reason: reason), score * score));
  }
  candidates.sort((a, b) {
    final byScore = b.$2.compareTo(a.$2);
    return byScore == 0 ? a.$1.node.compareTo(b.$1.node) : byScore;
  });
  return weightedPick(candidates.take(10).toList(), random);
}

enum SurpriseMode {
  any('Any'),
  samePattern('Same pattern'),
  weakSpots('Weak spots'),
  oldFriends('Old friends'),
  hard('Hard mode');

  const SurpriseMode(this.label);
  final String label;
}

typedef SurprisePick = ({String problem, String node, double weight});

({List<SurprisePick> candidates, bool relaxed}) surprisePool({
  required Iterable<Record> problems,
  required PracticeHistory history,
  required Iterable<Record> events,
  required String today,
  required SurpriseMode mode,
  required int cooldown,
  String? focus,
  Set<String> due = const {},
}) {
  final past = events.toList()
    ..sort(
      (a, b) => (b['shown_at'] as String).compareTo(a['shown_at'] as String),
    );
  final lastNode = past.firstOrNull?['node_id'];
  final cooled = <String>{
    for (final event in past)
      if (dayDifference(today, event['day'] as String) < cooldown)
        event['problem_id'] as String,
  };
  final available = problems.toList()
    ..sort((a, b) {
      final aLinkOnly = nonEmpty(a['statement']) == null;
      final bLinkOnly = nonEmpty(b['statement']) == null;
      if (aLinkOnly != bLinkOnly) return aLinkOnly ? 1 : -1;
      return (a['id'] as String).compareTo(b['id'] as String);
    });
  final cooledKeys = <String>{
    for (final problem in available)
      if (cooled.contains(problem['id'])) ...problemKeys(problem),
  };
  final lastSeen = <String, String>{};
  final byId = {for (final problem in available) problem['id']: problem};
  for (final event in past) {
    final id = event['problem_id'] as String;
    final day = event['day'] as String;
    lastSeen.putIfAbsent(id, () => day);
    final problem = byId[id];
    if (problem != null) {
      for (final key in problemKeys(problem)) {
        lastSeen.putIfAbsent(key, () => day);
      }
    }
  }
  final pool = <SurprisePick>[];
  final seen = <String>{};
  for (final problem in available) {
    if (nonEmpty(problem['statement']) == null &&
        sheetUrl(problem['url']) == null) {
      continue;
    }
    final attempts = history.forProblem(problem);
    final solved = attempts.where((a) => a['result'] == 'solved').firstOrNull;
    if (solved == null ||
        attempts.any((a) => countsAsSolved(a) && daysSince(a, today) < 3)) {
      continue;
    }
    final latest = attempts.first;
    final node = latest['subpattern_id'] as String;
    if (node == lastNode || mode == SurpriseMode.samePattern && node != focus) {
      continue;
    }
    final staleness = daysSince(latest, today);
    final recentRating = attempts
        .map((a) => a['confidence'])
        .whereType<int>()
        .firstOrNull;
    final confidence = (recentRating ?? 3).clamp(1, 5);
    final failures = attempts
        .where((a) => ['needed_solution', 'abandoned'].contains(a['result']))
        .length;
    final id = problem['id'] as String;
    final keys = problemKeys(problem);
    if (mode == SurpriseMode.weakSpots && confidence > 2 && failures == 0)
      continue;
    if (mode == SurpriseMode.oldFriends) {
      final recentlyShown = {id, ...keys}.any((key) {
        final shown = lastSeen[key];
        return shown != null && dayDifference(today, shown) < 30;
      });
      if (staleness < 30 || recentlyShown) continue;
    }
    if (keys.any(seen.contains)) continue;
    seen.addAll(keys);
    if (keys.any(cooledKeys.contains)) cooled.add(id);
    final weight =
        (1 + staleness / 30) *
        (1 + (5 - confidence) / 5) *
        (1 + 0.5 * failures) *
        (1 + weakness(history, node, today)) *
        (due.contains(id) ? 2 : 1);
    pool.add((problem: id, node: node, weight: weight));
  }
  final filtered = pool.where((p) => !cooled.contains(p.problem)).toList();
  final relaxed = filtered.length < 5 && filtered.length < pool.length;
  final candidates = relaxed ? pool : filtered;
  candidates.sort((a, b) => a.problem.compareTo(b.problem));
  return (candidates: candidates, relaxed: relaxed);
}

int derivedStreak({
  required String today,
  required Map<String, bool> complete,
  required int freezesPerWeek,
}) {
  if (complete.isEmpty) return 0;
  final first = complete.keys.reduce((a, b) => a.compareTo(b) < 0 ? a : b);
  final through = complete[today] == true ? today : shiftDay(today, -1);
  var streak = 0;
  var earned = 0;
  var week = '';
  var frozen = 0;
  for (var day = first; day.compareTo(through) <= 0; day = shiftDay(day, 1)) {
    final monday = shiftDay(day, 1 - DateTime.parse(day).weekday);
    if (week != monday) {
      week = monday;
      frozen = 0;
    }
    if (complete[day] == true) {
      streak++;
      earned = streak;
    } else if (streak > 0 && frozen < freezesPerWeek) {
      frozen++;
      streak++;
    } else {
      streak = 0;
      earned = 0;
    }
  }
  return earned;
}
