import 'dart:math';

import 'paste.dart';
import 'practice_selection.dart';
import 'sheet_data.dart';

const reviewIntervals = [3, 7, 14, 30, 60, 120];
const failedResults = {'needed_solution', 'abandoned'};

bool solvedUnaided(Record attempt) =>
    attempt['result'] == 'solved' && (attempt['hints'] ?? 0) == 0;

typedef ReviewSchedule = ({String dueOn, int stage, String attemptId});
typedef ScheduledReview = ({Record problem, Record latest, String dueOn});

ReviewSchedule? reviewSchedule(Iterable<Record> attempts, String today) {
  final history = <({Record attempt, String day, DateTime created})>[];
  for (final attempt in attempts) {
    final created = recordTime(attempt, 'created_at');
    final day = attemptDay(attempt);
    if (created == null || day == null || day.compareTo(today) > 0) continue;
    if (!countsAsSolved(attempt) &&
        !failedResults.contains(attempt['result'])) {
      continue;
    }
    history.add((attempt: attempt, day: day, created: created));
  }
  history.sort((a, b) {
    final byDay = a.day.compareTo(b.day);
    if (byDay != 0) return byDay;
    final byTime = a.created.compareTo(b.created);
    return byTime != 0
        ? byTime
        : (a.attempt['id'] as String).compareTo(b.attempt['id'] as String);
  });

  ReviewSchedule? schedule;
  for (final entry in history) {
    final attempt = entry.attempt;
    final failed = failedResults.contains(attempt['result']);
    if (schedule == null && failed) continue;
    final confidence = attempt['confidence'];
    final passed =
        solvedUnaided(attempt) && confidence is int && confidence >= 3;
    final previous = schedule?.stage;
    final stage = previous == null || failed
        ? 0
        : passed
        ? min(previous + 1, reviewIntervals.length - 1)
        : max(previous - 1, 0);
    schedule = (
      dueOn: shiftDay(entry.day, failed ? 1 : reviewIntervals[stage]),
      stage: stage,
      attemptId: attempt['id'] as String,
    );
  }
  return schedule;
}

bool hasProblemStatement(Record problem) =>
    nonEmpty(problem['statement']) != null || sheetUrl(problem['url']) != null;

List<ScheduledReview> dueReviews(
  PracticeHistory index,
  Iterable<Record> problems,
  String today,
) {
  final reviews = <ScheduledReview>[];
  for (final problem in problems) {
    final attempts = index.forProblem(problem);
    if (attempts.isEmpty) continue;
    final schedule = reviewSchedule(attempts, today);
    if (schedule != null && schedule.dueOn.compareTo(today) <= 0) {
      reviews.add((
        problem: problem,
        latest: attempts.firstWhere((a) => a['id'] == schedule.attemptId),
        dueOn: schedule.dueOn,
      ));
    }
  }
  return reviews..sort((a, b) {
    final byDate = a.dueOn.compareTo(b.dueOn);
    if (byDate != 0) return byDate;
    final aHasStatement = nonEmpty(a.problem['statement']) != null;
    final bHasStatement = nonEmpty(b.problem['statement']) != null;
    if (aHasStatement != bHasStatement) return aHasStatement ? -1 : 1;
    final aPlayable = hasProblemStatement(a.problem);
    final bPlayable = hasProblemStatement(b.problem);
    if (aPlayable != bPlayable) return aPlayable ? -1 : 1;
    return (a.problem['id'] as String).compareTo(b.problem['id'] as String);
  });
}

String weekStart(String day) => shiftDay(day, 1 - DateTime.parse(day).weekday);

bool revisionIsOpen(String week, String today, int completed, int total) {
  final age = dayDifference(today, week);
  return completed < total &&
      age >= 0 &&
      (age < 7 || age < 14 && completed > 0);
}

List<(Record, double)> rankRevisionNodes({
  required Iterable<Record> nodes,
  required PracticeHistory index,
  required String today,
  required Iterable<Record> sheetItems,
  required Map<String, Record> problems,
  required Iterable<Record> drills,
  required Iterable<Record> attempts,
}) {
  final sheetCounts = <String, (int, int)>{};
  for (final item in sheetItems) {
    final problem = problems[item['problem_id']];
    if (problem == null) continue;
    final node = sheetPatternFor(item, problem, index, nodes);
    if (node == null) continue;
    final (total, unsolved) = sheetCounts[node] ?? (0, 0);
    sheetCounts[node] = (
      total + 1,
      unsolved + (index.isSolved(problem) ? 0 : 1),
    );
  }
  final confusion = <String, (int, int)>{};
  void guess(String node, bool correct) {
    final (total, wrong) = confusion[node] ?? (0, 0);
    confusion[node] = (total + 1, wrong + (correct ? 0 : 1));
  }

  for (final drill in drills) {
    if (drill['correct'] case final bool correct) {
      guess(drill['node_id'] as String, correct);
    }
  }
  for (final attempt in attempts) {
    if (attempt['surprise_id'] != null &&
        attempt['guess_before_hint'] == true &&
        attempt['guess_correct'] is bool) {
      guess(
        attempt['subpattern_id'] as String,
        attempt['guess_correct'] as bool,
      );
    }
  }
  final ranked = <(Record, double)>[];
  for (final node in nodes.where((n) => n['active'] == true)) {
    final id = node['id'] as String;
    final history = index.byNode[id] ?? [];
    final age = history.isEmpty
        ? 60
        : history.map((a) => daysSince(a, today)).reduce(min);
    final (sheetTotal, lag) = sheetCounts[id] ?? (0, 0);
    if ((history.isEmpty || age > 90) && lag == 0) continue;
    final recent = history.where((a) => daysSince(a, today) <= 60).toList();
    final failures = recent.where((a) => !solvedUnaided(a)).length;
    final (guesses, wrong) = confusion[id] ?? (0, 0);
    final score =
        0.35 * weakness(index, id, today) +
        0.25 * min(age, 60) / 60 +
        0.20 * (recent.isEmpty ? 0 : failures / recent.length) +
        0.10 * (sheetTotal == 0 ? 0 : lag / sheetTotal) +
        0.10 * (guesses == 0 ? 0 : wrong / guesses);
    ranked.add((node, score));
  }
  return ranked..sort((a, b) {
    final score = b.$2.compareTo(a.$2);
    return score != 0
        ? score
        : (a.$1['id'] as String).compareTo(b.$1['id'] as String);
  });
}
