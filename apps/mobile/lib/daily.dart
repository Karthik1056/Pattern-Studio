import 'dart:math';

import 'paste.dart';
import 'practice_selection.dart';
import 'reviews.dart';
import 'sheet_data.dart';
import 'store.dart';

const goalTitles = {
  'AB': 'Pattern + sheet problem',
  'A': 'Pattern only',
  'B': 'Sheet problem only',
  'ABC': 'All three tasks',
};

class PracticeLog {
  const PracticeLog({
    required this.context,
    this.day,
    this.slot,
    this.suggested,
    this.secondary = const [],
    this.surpriseId,
    this.hiddenPattern,
    this.guess,
    this.guessMade,
    this.recognition,
    this.solveSeconds,
    this.hintLevel = 0,
    this.hard = false,
    this.displayTitle,
    this.revisionId,
    this.revisionNode,
    this.blindId,
  });

  final String context;
  final String? day;
  final String? slot;
  final String? suggested;
  final List<String> secondary;
  final String? surpriseId;
  final String? hiddenPattern;
  final String? guess;
  final bool? guessMade;
  final int? recognition;
  final int? solveSeconds;
  final int hintLevel;
  final bool hard;
  final String? displayTitle;
  final String? revisionId;
  final String? revisionNode;
  final String? blindId;
}

// Constructed from an allowlist, independently of guess and answer metadata.
class SurpriseReveal {
  const SurpriseReveal._({
    required this.id,
    required this.title,
    required this.statement,
    required this.url,
    required this.mode,
    required this.startedAt,
    required this.relaxed,
    required this.guessRecorded,
    required this.hintUsed,
  });

  final String id;
  final String title;
  final String? statement;
  final Uri? url;
  final SurpriseMode mode;
  final DateTime startedAt;
  final bool relaxed;
  final bool guessRecorded;
  final bool hintUsed;

  Record toJson() => {
    'id': id,
    'title': title,
    'statement': statement,
    'url': url?.toString(),
    'mode': mode.name,
    'started_at': startedAt.toIso8601String(),
    'cooldown_relaxed': relaxed,
    'guess_recorded': guessRecorded,
    'hint_used': hintUsed,
  };
}

class DailyPractice {
  DailyPractice(this.store, {DateTime Function()? clock, Random? random})
    : clock = clock ?? DateTime.now,
      random = random ?? Random.secure();

  final Store store;
  final DateTime Function() clock;
  final Random random;

  String get today => localDay(clock());
  PracticeHistory get history =>
      PracticeHistory(store.entries('problems'), store.entries('attempts'));
  Record get settings => {
    'id': 'practice',
    'goal': 'AB',
    'grace': false,
    'freezes': 1,
    'cooldown': 14,
    ...practiceScheduleDefaults,
    ...?store.get('daily_settings', 'practice'),
  };

  Future<void> configure(Record changes) => store.write(() async {
    final value = {...settings, ...changes};
    if (!goalTitles.containsKey(value['goal']) ||
        value['grace'] is! bool ||
        value['freezes'] is! int ||
        (value['freezes'] as int) < 0 ||
        (value['freezes'] as int) > 7 ||
        value['cooldown'] is! int ||
        (value['cooldown'] as int) < 0 ||
        !validPracticeSchedule(value)) {
      throw const FormatException('Invalid daily settings.');
    }
    await store.commit([store.row('daily_settings', 'practice', value)]);
  });

  List<ScheduledReview> reviewsDue({PracticeHistory? index}) =>
      dueReviews(index ?? history, store.entries('problems'), today);

  List<Record> sheetItems(String sheet) => store.sheetItemsFor(sheet);

  String? sheetPattern(Record item, {PracticeHistory? index}) {
    final problem = store.get('problems', item['problem_id'] as String)!;
    return sheetPatternFor(item, problem, index ?? history, store.subpatterns);
  }

  PracticeLog sheetLog(Record item, {String? day}) => PracticeLog(
    context: day == null ? 'sheet' : 'daily_b',
    day: day,
    slot: day == null ? null : 'B',
    suggested: sheetPattern(item),
    secondary: (item['pattern_ids'] as List).cast<String>().skip(1).toList(),
  );

  Record? card(String day) => store.get('daily_cards', day);
  Record item(Record card, String slot) =>
      (card['items'] as Record)[slot] as Record;

  Record? completedAttempt(Record card, String slot) =>
      _completion(card, slot, store.entries('attempts'));

  Record? _completion(Record card, String slot, Iterable<Record> attempts) {
    final target = item(card, slot);
    if (target['problem_id'] == null) return null;
    final deadline = recordTime(card, 'deadline')!;
    return attempts.where((attempt) {
      final instant = recordTime(attempt, 'created_at');
      return attempt['daily_day'] == card['id'] &&
          attempt['daily_slot'] == slot &&
          attempt['problem_id'] == target['problem_id'] &&
          (slot == 'C'
              ? attempt['surprise_id'] == target['event_id']
              : countsAsSolved(attempt)) &&
          instant != null &&
          instant.isBefore(deadline);
    }).firstOrNull;
  }

  String status(Record card, String slot) {
    if (completedAttempt(card, slot) != null) return 'Done';
    if (!clock().isBefore(recordTime(card, 'deadline')!)) return 'Expired';
    final selected = item(card, slot);
    if (slot == 'B' &&
        selected['problem_id'] == null &&
        card['skipped_b'] != null) {
      return 'Skipped';
    }
    return selected['started_at'] == null ? 'Pending' : 'In progress';
  }

  ({int daily, int surprise}) streaks() {
    final cards = store.entries('daily_cards');
    final grouped = <String, List<Record>>{};
    for (final attempt in store.entries('attempts')) {
      if (attempt['daily_day'] case final String day) {
        grouped.putIfAbsent(day, () => []).add(attempt);
      }
    }
    final daily = <String, bool>{};
    final surprise = <String, bool>{};
    for (final card in cards) {
      final day = card['id'] as String;
      final attempts = grouped[day] ?? [];
      daily[day] = (card['goal'] as String)
          .split('')
          .every((slot) => _completion(card, slot, attempts) != null);
      surprise[day] = _completion(card, 'C', attempts) != null;
    }
    final yesterday = shiftDay(today, -1);
    final prior = card(yesterday);
    final todayOrGrace =
        prior != null &&
            daily[yesterday] != true &&
            !clock().isAfter(recordTime(prior, 'deadline')!) &&
            daily[today] != true
        ? yesterday
        : today;
    return (
      daily: derivedStreak(
        today: todayOrGrace,
        complete: daily,
        freezesPerWeek: settings['freezes'] as int,
      ),
      surprise: derivedStreak(
        today: todayOrGrace,
        complete: surprise,
        freezesPerWeek: 0,
      ),
    );
  }

  Record? graceCard() {
    final prior = card(shiftDay(today, -1));
    if (prior == null || !clock().isBefore(recordTime(prior, 'deadline')!)) {
      return null;
    }
    return prior;
  }

  List<Record> _ladder(String node) {
    final problems = store
        .entries('problems')
        .where(
          (p) => p['target_subpattern_id'] == node && p['batch_id'] != null,
        )
        .toList();
    problems.sort((a, b) {
      final first =
          store.get('batches', a['batch_id'] as String)?['created_at']
              as String? ??
          '';
      final second =
          store.get('batches', b['batch_id'] as String)?['created_at']
              as String? ??
          '';
      final batch = second.compareTo(first);
      return batch != 0
          ? batch
          : (a['slot_index'] as int).compareTo(b['slot_index'] as int);
    });
    return problems;
  }

  Record? _nextLadder(String node, PracticeHistory index, Set<String> omit) =>
      _ladder(
        node,
      ).where((p) => !omit.contains(p['id']) && !index.isSolved(p)).firstOrNull;

  Record? _dailyProblem(
    String nodeId,
    PracticeHistory index,
    Set<String> omit,
  ) {
    final generated = _nextLadder(nodeId, index, omit);
    if (generated != null) return generated;
    final node = store.nodes.where((n) => n['id'] == nodeId).firstOrNull;
    if (node == null) return null;
    final choices = <Record>[];
    for (final reference in (node['canonical'] as List? ?? []).cast<Record>()) {
      if (reference['verified'] != true) continue;
      final keys = problemKeys(reference);
      if (keys.isEmpty) continue;
      final saved = store
          .entries('problems')
          .where((p) => problemKeys(p).any(keys.contains))
          .firstOrNull;
      final problem =
          saved ??
          <String, dynamic>{
            ...reference,
            'id': 'external:${keys.first}',
            'target_subpattern_id': nodeId,
          };
      if (!omit.contains(problem['id'])) choices.add(problem);
    }
    return choices.where((p) => !index.isSolved(p)).firstOrNull ??
        choices.firstOrNull;
  }

  Future<Record> _fillDailyProblem(Record saved) async {
    final a = item(saved, 'A');
    if (a['problem_id'] != null ||
        a['node_id'] is! String ||
        completedAttempt(saved, 'A') != null)
      return saved;
    final choice = _dailyProblem(a['node_id'] as String, history, {
      if (item(saved, 'B')['problem_id'] case final String id) id,
    });
    if (choice == null) return saved;
    return _updateItem(saved, 'A', {
      ...a,
      'problem_id': choice['id'],
    }, problem: choice);
  }

  Record _sheetChoice(Record sheetItem, String reason) => {
    'problem_id': sheetItem['problem_id'],
    'sheet_item_id': sheetItem['id'],
    'reason': reason,
  };

  Record _chooseB(PracticeHistory index, String day, Set<String> omit) {
    final prefs = settings;
    final active = prefs['active_sheet'] as String?;
    final focus = nonEmpty(prefs['focus_topic'])?.toLowerCase();
    final sheets = store.entries('sheets');
    final ordered = [
      if (active != null) ...sheetItems(active),
      for (final sheet in sheets)
        if (sheet['id'] != active) ...sheetItems(sheet['id'] as String),
    ];
    bool solvable(Record i) =>
        !omit.contains(i['problem_id']) &&
        !index.isSolved(store.get('problems', i['problem_id'] as String)!);
    final unsolved = ordered.where(solvable).toList();
    bool inFocus(Record i) =>
        focus != null &&
        [
          i['section'],
          i['subsection'],
        ].any((s) => nonEmpty(s)?.toLowerCase() == focus);
    final skipped = card(shiftDay(day, -1))?['skipped_b'] as Record?;
    if (skipped?['problem_id'] case final String skippedId) {
      final returning = unsolved
          .where((i) => i['problem_id'] == skippedId)
          .firstOrNull;
      if (returning != null) {
        return _sheetChoice(returning, 'Skipped yesterday.');
      }
      final ladder = store.get('problems', skippedId);
      if (ladder != null &&
          ladder['batch_id'] != null &&
          !omit.contains(skippedId) &&
          !index.isSolved(ladder)) {
        return {'problem_id': skippedId, 'reason': 'Skipped yesterday.'};
      }
    }
    final nextActive = active == null
        ? null
        : unsolved.where((i) => i['sheet_id'] == active).firstOrNull;
    if (nextActive != null) {
      return _sheetChoice(
        nextActive,
        'Next unsolved problem on your active sheet.',
      );
    }
    final focused = unsolved.where(inFocus).firstOrNull;
    if (focused != null) {
      return _sheetChoice(
        focused,
        'Next unsolved problem in your focus topic.',
      );
    }
    if (active != null) {
      final activeItems = ordered.where((i) => i['sheet_id'] == active);
      if (activeItems.isNotEmpty &&
          activeItems.every(
            (i) => index.isSolved(
              store.get('problems', i['problem_id'] as String)!,
            ),
          )) {
        final ladder = _weakLadder(index, day, omit);
        if (ladder != null) return ladder;
      }
    }
    if ((active != null || focus != null) && unsolved.isNotEmpty) {
      return _sheetChoice(
        unsolved.first,
        'Next unsolved problem on another local sheet.',
      );
    }
    if (unsolved.isNotEmpty) {
      final candidates = unsolved
          .take(20)
          .map(
            (i) => (
              item: i,
              score: weakness(index, sheetPattern(i, index: index), day),
            ),
          );
      final best = candidates.reduce((a, b) => a.score >= b.score ? a : b);
      return _sheetChoice(
        best.item,
        'Selected from the next 20 unsolved sheet problems.',
      );
    }
    return _weakLadder(index, day, omit) ??
        {'reason': 'Import a sheet or add ladder problems.'};
  }

  Record? _weakLadder(PracticeHistory index, String day, Set<String> omit) {
    final fallback = store
        .entries('problems')
        .where(
          (p) =>
              p['batch_id'] != null &&
              !omit.contains(p['id']) &&
              !index.isSolved(p),
        )
        .map(
          (p) =>
              (p, weakness(index, p['target_subpattern_id'] as String?, day)),
        )
        .fold<(Record, double)?>(
          null,
          (best, p) => best == null || p.$2 > best.$2 ? p : best,
        );
    return fallback == null
        ? null
        : {
            'problem_id': fallback.$1['id'],
            'reason': 'An unsolved ladder problem from a weak pattern.',
          };
  }

  Future<Record> openCard({bool regenerate = false}) => store.write(() async {
    final now = clock();
    final day = localDay(now);
    final existing = card(day);
    if (existing != null && !regenerate) return _fillDailyProblem(existing);
    final index = history;
    final recent = <String>{
      for (final saved in store.entries('daily_cards'))
        if (saved['id'] != day &&
            dayDifference(day, saved['id'] as String) >= 1 &&
            dayDifference(day, saved['id'] as String) <= 7 &&
            item(saved, 'A')['node_id'] is String)
          item(saved, 'A')['node_id'] as String,
    };
    final prefs = settings;
    final eligible = store.subpatterns.where(eligibleForPatternOfDay).toList();
    final grouped = <String, List<Record>>{};
    for (final problem in store.entries('problems')) {
      if (problem['batch_id'] != null &&
          problem['target_subpattern_id'] is String) {
        grouped
            .putIfAbsent(problem['target_subpattern_id'] as String, () => [])
            .add(problem);
      }
    }
    final gaps = <String, double>{
      for (final entry in grouped.entries)
        entry.key:
            1 -
            entry.value.where(index.isSolved).length /
                (10 * entry.value.map((p) => p['batch_id']).toSet().length),
    };
    bool keep(String slot) =>
        existing != null &&
        (item(existing, slot)['started_at'] != null ||
            completedAttempt(existing, slot) != null);
    final oldA = existing == null
        ? null
        : item(existing, 'A')['node_id'] as String?;
    final exclusion = {...recent, ?oldA};
    final mastery = (regenerate || prefs['focus_node'] != null)
        ? null
        : activeMasteryNode(
            eligible: eligible,
            history: index,
            dailyCards: store.entries('daily_cards'),
            today: day,
          );
    final selected = keep('A')
        ? null
        : mastery != null
        ? (node: mastery.node, reason: mastery.reason)
        : choosePattern(
            eligible: eligible,
            recent: eligible.any((n) => !exclusion.contains(n['id']))
                ? exclusion
                : recent,
            history: index,
            coverageGaps: gaps,
            today: day,
            random: random,
            focus: prefs['focus_node'] as String?,
          );
    final selectedProblem = selected == null
        ? null
        : _dailyProblem(selected.node, index, {});
    final a = keep('A')
        ? item(existing!, 'A')
        : selected == null
        ? {'reason': 'No eligible sub-pattern outside the seven-day rotation.'}
        : {
            'node_id': selected.node,
            'problem_id': selectedProblem?['id'],
            'reason': selected.reason,
          };
    final bOmit = <String>{
      if (a['problem_id'] case final String id) id,
      if ((existing?['skipped_b'] as Record?)?['problem_id']
          case final String id)
        id,
    };
    final oldB = existing == null
        ? null
        : item(existing, 'B')['problem_id'] as String?;
    final b = keep('B')
        ? item(existing!, 'B')
        : _chooseB(index, day, {...bOmit, ?oldB});
    final updated = <String, dynamic>{
      ...?existing,
      'id': day,
      'goal': existing?['goal'] ?? prefs['goal'],
      'created_at': existing?['created_at'] ?? now.toUtc().toIso8601String(),
      'offset_minutes':
          existing?['offset_minutes'] ?? now.timeZoneOffset.inMinutes,
      'deadline':
          existing?['deadline'] ??
          DateTime(
            now.year,
            now.month,
            now.day + 1,
            prefs['grace'] == true ? 3 : 0,
          ).toUtc().toIso8601String(),
      'items': {
        'A': a,
        'B': b['problem_id'] == null && oldB != null ? item(existing!, 'B') : b,
        'C': existing == null
            ? {'reason': 'Re-solve something from your practice history.'}
            : item(existing, 'C'),
      },
    };
    final job = regenerate && existing != null ? newId() : null;
    await store.commit([
      if (selectedProblem != null &&
          store.get('problems', selectedProblem['id'] as String) == null)
        store.row('problems', selectedProblem['id'] as String, selectedProblem),
      store.row('daily_cards', day, updated),
      if (job != null)
        store.row('jobs', job, {
          'id': job,
          'origin': 'daily_regenerate',
          'day': day,
          'previous': existing!['items'],
          'created_at': now.toUtc().toIso8601String(),
        }),
    ]);
    return updated;
  });

  Future<Record> _updateItem(
    Record card,
    String slot,
    Record item, {
    Record? problem,
  }) async {
    final updated = {
      ...card,
      'items': {...card['items'] as Record, slot: item},
    };
    await store.commit([
      if (problem != null &&
          store.get('problems', problem['id'] as String) == null)
        store.row('problems', problem['id'] as String, problem),
      store.row('daily_cards', card['id'] as String, updated),
    ]);
    return updated;
  }

  Record _openDay(String day) {
    final saved = card(day);
    if (saved == null || !clock().isBefore(recordTime(saved, 'deadline')!)) {
      throw const FormatException('This Daily Card has expired.');
    }
    return saved;
  }

  Future<Record> start(String day, String slot) => store.write(() async {
    final saved = slot == 'A'
        ? await _fillDailyProblem(_openDay(day))
        : _openDay(day);
    final current = item(saved, slot);
    final problem =
        current['problem_id'] ??
        (slot == 'A' && current['node_id'] is String
            ? (_nextLadder(current['node_id'] as String, history, {
                if (item(saved, 'B')['problem_id'] case final String id) id,
              })?['id'])
            : null);
    if (problem == null ||
        current['started_at'] != null && current['problem_id'] == problem) {
      return saved;
    }
    return _updateItem(saved, slot, {
      ...current,
      'problem_id': problem,
      'started_at': current['started_at'] ?? clock().toUtc().toIso8601String(),
    });
  });

  Future<Record> skipB(String day) => store.write(() async {
    final saved = _openDay(day);
    final b = item(saved, 'B');
    if (saved['skipped_b'] != null ||
        b['problem_id'] == null ||
        completedAttempt(saved, 'B') != null) {
      return saved;
    }
    return _updateItem(
      {
        ...saved,
        'skipped_b': {...b, 'skipped_at': clock().toUtc().toIso8601String()},
      },
      'B',
      _chooseB(history, day, {
        b['problem_id'] as String,
        if (item(saved, 'A')['problem_id'] case final String id) id,
      }),
    );
  });

  SurpriseReveal? revealForDay(String day) {
    final saved = card(day);
    final id = saved == null ? null : item(saved, 'C')['event_id'] as String?;
    return id == null ? null : reveal(id);
  }

  SurpriseReveal? reveal(String id) {
    final event = store.get('surprise_events', id);
    if (event == null) return null;
    final problem = store.get('problems', event['problem_id'] as String)!;
    final statement = nonEmpty(problem['statement']);
    final url = statement == null ? sheetUrl(problem['url']) : null;
    return SurpriseReveal._(
      id: id,
      title: statement == null
          ? problem['title'] as String
          : 'Surprise problem',
      statement: statement,
      url: url == null
          ? null
          : Uri(
              scheme: 'https',
              host: url.host,
              port: url.hasPort ? url.port : null,
              path: url.path,
            ),
      mode: SurpriseMode.values.byName(event['mode'] as String),
      startedAt: recordTime(event, 'shown_at')!,
      relaxed: event['relaxed'] == true,
      guessRecorded: event['guess_at'] != null,
      hintUsed: event['hint_at'] != null,
    );
  }

  Future<SurpriseReveal?> openSurprise(String day, SurpriseMode mode) =>
      store.write(() async {
        final saved = _openDay(day);
        final existing = revealForDay(day);
        if (existing != null) return existing;
        final index = history;
        final pool = surprisePool(
          problems: store.entries('problems'),
          history: index,
          events: store.entries('surprise_events'),
          today: today,
          mode: mode,
          cooldown: settings['cooldown'] as int,
          focus: item(saved, 'A')['node_id'] as String?,
          due: {
            for (final review in reviewsDue(index: index))
              review.problem['id'] as String,
          },
        );
        final selected = weightedPick(
          pool.candidates.map((p) => (p, p.weight)).toList(),
          random,
        );
        if (selected == null) return null;
        final id = newId();
        final started = clock().toUtc().toIso8601String();
        final historyBefore = index.forProblem(
          store.get('problems', selected.problem)!,
        );
        await store.commit([
          store.row('surprise_events', id, {
            'id': id,
            'day': day,
            'problem_id': selected.problem,
            'node_id': selected.node,
            'prior_attempt_id': historyBefore
                .where(countsAsSolved)
                .firstOrNull?['id'],
            'mode': mode.name,
            'weight': selected.weight,
            'relaxed': pool.relaxed,
            'shown_at': started,
          }),
          store.row('daily_cards', day, {
            ...saved,
            'items': {
              ...saved['items'] as Record,
              'C': {
                'problem_id': selected.problem,
                'event_id': id,
                'reason':
                    'Selected using recency, confidence and prior attempts.',
                'started_at': started,
              },
            },
          }),
        ]);
        return reveal(id);
      });

  Future<void> guess(String id, String? label) => store.write(() async {
    final event = store.get('surprise_events', id)!;
    if (event['guess_at'] != null) return;
    if (label != null && !store.validSubpattern(label)) {
      throw const FormatException('Choose a sub-pattern from the catalogue.');
    }
    final now = clock();
    await store.commit([
      store.row('surprise_events', id, {
        ...event,
        'guess': label,
        'guess_at': now.toUtc().toIso8601String(),
        'guess_before_hint': event['hint_at'] == null,
        'guess_seconds': max(
          0,
          now.difference(recordTime(event, 'shown_at')!).inSeconds,
        ),
      }),
    ]);
  });

  Future<String?> hint(String id) => store.write(() async {
    final event = store.get('surprise_events', id)!;
    if (event['mode'] == SurpriseMode.hard.name) return null;
    if (event['hint_at'] == null) {
      await store.commit([
        store.row('surprise_events', id, {
          ...event,
          'hint_at': clock().toUtc().toIso8601String(),
        }),
      ]);
    }
    return nodeName(event['node_id'] as String);
  });

  String nodeName(String id) =>
      store.nodes.where((n) => n['id'] == id).firstOrNull?['name'] as String? ??
      id;

  Record? surpriseAttempt(String id) => store
      .entries('attempts')
      .where((a) => a['surprise_id'] == id)
      .firstOrNull;

  ({PracticeLog log, Record problem}) surpriseLog(String id) {
    final event = store.get('surprise_events', id)!;
    if (event['guess_at'] == null) {
      throw const FormatException('Record your guess first.');
    }
    final problem = store.get('problems', event['problem_id'] as String)!;
    return (
      log: PracticeLog(
        context: 'surprise',
        day: event['day'] as String,
        slot: 'C',
        surpriseId: id,
        hiddenPattern: event['node_id'] as String,
        guess: event['guess'] as String?,
        guessMade:
            event['guess_before_hint'] as bool? ?? event['hint_at'] == null,
        recognition: event['guess_seconds'] as int?,
        solveSeconds: max(
          0,
          clock().difference(recordTime(event, 'shown_at')!).inSeconds,
        ),
        hintLevel: event['hint_at'] == null ? 0 : 1,
        hard: event['mode'] == SurpriseMode.hard.name,
        displayTitle: reveal(id)?.title,
      ),
      problem: problem,
    );
  }

  ({Record attempt, Record? prior, String pattern})? comparison(String id) {
    final attempt = surpriseAttempt(id);
    if (attempt == null) return null;
    final event = store.get('surprise_events', id)!;
    final prior = event['prior_attempt_id'] as String?;
    return (
      attempt: attempt,
      prior: prior == null ? null : store.get('attempts', prior),
      pattern: nodeName(event['node_id'] as String),
    );
  }

  bool _under(String node, String ancestor) =>
      node == ancestor || node.startsWith('$ancestor.');

  Future<Record?> openDrill(String day) => store.write(() async {
    final saved = _openDay(day);
    final target = item(saved, 'A')['node_id'] as String?;
    if (target == null) return null;
    final id = '$day:$target';
    final stored = store.get('recognition_drills', id);
    if (stored != null) return stored;
    final pairs =
        (store.seed['recognition'] as Record?)?['confusable_pairs'] as List? ??
        [];
    final alternatives = <String>{
      for (final pair in pairs)
        for (final root in (pair['nodes'] as List).cast<String>())
          if ((pair['nodes'] as List).any(
            (other) => other != root && _under(target, other as String),
          ))
            root,
    };
    final index = history;
    final fromBank = <Record>[];
    for (final problem in store.entries('problems')) {
      final statement = nonEmpty(problem['statement']);
      if (statement == null) continue;
      final latest = index.forProblem(problem).firstOrNull;
      final node =
          latest?['subpattern_id'] ??
          (problem['source'] == 'original'
              ? problem['target_subpattern_id']
              : null);
      if (node is! String) continue;
      fromBank.add({
        'problem_id': problem['id'],
        'text': statement,
        'node_id': node,
        'solved': index.isSolved(problem),
      });
    }
    fromBank.shuffle(random);
    final bank = [
      ...fromBank.where((p) => p['solved'] == true),
      ...fromBank.where((p) => p['solved'] != true),
    ];
    Iterable<Record> references(String node) sync* {
      final entry = store.nodes.where((n) => n['id'] == node).firstOrNull;
      for (final problem
          in (entry?['canonical'] as List? ?? []).cast<Record>()) {
        if (problem['verified'] == true && nonEmpty(problem['title']) != null) {
          yield {'text': problem['title'], 'node_id': node, 'reference': true};
        }
      }
    }

    final correct = [
      ...bank.where((p) => p['node_id'] == target),
      ...references(target),
    ].firstOrNull;
    if (correct == null) return null;
    final decoyNodes = store.subpatterns
        .map((n) => n['id'] as String)
        .where(
          (id) =>
              !_under(id, target) &&
              alternatives.any((root) => _under(id, root)),
        )
        .toSet();
    final decoys = <Record>[];
    final texts = {normalize(correct['text'] as String)};
    for (final p in [
      ...bank.where((p) => decoyNodes.contains(p['node_id'])),
      for (final node in decoyNodes) ...references(node),
    ]) {
      if (texts.add(normalize(p['text'] as String))) decoys.add(p);
      if (decoys.length == 2) break;
    }
    if (decoys.length < 2) return null;
    final choices = [correct, ...decoys]..shuffle(random);
    final drill = <String, dynamic>{
      'id': id,
      'day': day,
      'node_id': target,
      'choices': choices,
      'answer': choices.indexOf(correct),
      'opened_at': clock().toUtc().toIso8601String(),
    };
    final slot = item(saved, 'A');
    await store.commit([
      store.row('recognition_drills', id, drill),
      if (slot['started_at'] == null)
        store.row('daily_cards', day, {
          ...saved,
          'items': {
            ...saved['items'] as Record,
            'A': {...slot, 'started_at': drill['opened_at']},
          },
        }),
    ]);
    return drill;
  });

  Future<Record> answerDrill(String id, int choice, Map<int, String> guesses) =>
      store.write(() async {
        final drill = store.get('recognition_drills', id)!;
        if (drill['picked'] != null) return drill;
        if (choice < 0 ||
            choice >= 3 ||
            guesses.entries.any(
              (g) => g.key < 0 || g.key >= 3 || !store.validSubpattern(g.value),
            )) {
          throw const FormatException('Invalid drill answer.');
        }
        final updated = {
          ...drill,
          'picked': choice,
          'correct': drill['answer'] == choice,
          'answered_day': today,
          'guesses': {for (final g in guesses.entries) '${g.key}': g.value},
          'seconds': max(
            0,
            clock().difference(recordTime(drill, 'opened_at')!).inSeconds,
          ),
        };
        await store.commit([store.row('recognition_drills', id, updated)]);
        return updated;
      });
}
