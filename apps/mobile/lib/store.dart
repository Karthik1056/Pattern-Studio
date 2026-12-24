import 'dart:async';
import 'dart:convert';
import 'dart:isolate';
import 'dart:math';

import 'package:flutter/services.dart';

import 'analytics.dart' show csvRows;
import 'coverage_wire.dart';
import 'paste.dart';
import 'practice_selection.dart';
import 'reviews.dart';
import 'sheet_data.dart';

const platform = MethodChannel('pattern_studio/storage');
const levels = ['L1', 'L1', 'L2', 'L2', 'L2', 'L3', 'L3', 'L4', 'L5', 'Timed'];
const privateCollections = [
  'custom_nodes',
  'problems',
  'attempts',
  'batches',
  'edits',
  'jobs',
  'status',
  'prompt_edits',
  ...phaseTwoCollections,
  'revisions',
  'blind_sessions',
  'problem_exposures',
  'weekly_reports',
  'coverage_cache',
  'coverage_decisions',
  'pasted_labels',
  'preferences',
  'llm_calls',
];
const appThemes = {'system', 'light', 'dark'};
const hostedSources = {'codeforces', 'atcoder'};
const manualRefreshOptions = {1, 15, 60, 1440};
const preferenceDefaults = <String, dynamic>{
  'theme': 'light',
  'language': '',
  'codeforces': true,
  'atcoder': true,
  'refresh_minutes': 1,
  'hide_pattern_names': true,
  'starred_problems': <String>[],
};

bool validPreferences(Record values) =>
    values.keys.every(preferenceDefaults.containsKey) &&
    appThemes.contains(values['theme']) &&
    values['language'] is String &&
    (values['language'] as String).length <= 40 &&
    manualRefreshOptions.contains(values['refresh_minutes']) &&
    hostedSources.every((source) => values[source] is bool) &&
    values['hide_pattern_names'] is bool &&
    values['starred_problems'] is List &&
    (values['starred_problems'] as List).every((id) => id is String);
const phaseTwoCollections = [
  'sheets',
  'sheet_items',
  'daily_settings',
  'daily_cards',
  'surprise_events',
  'recognition_drills',
];
const editableNodeFields = {
  'name',
  'definition',
  'brute_force',
  'optimization',
  'signals',
  'traps',
  'aliases',
};
const statuses = ['Not started', 'Learning', 'Practicing', 'Confident'];
const practiceScheduleDefaults = {
  'revision_weekday': DateTime.saturday,
  'reminders_enabled': false,
  'morning_enabled': false,
  'morning_minute': 8 * 60,
  'revision_minute': 9 * 60,
  'evening_minute': 20 * 60,
  'quiet_start': 22 * 60,
  'quiet_end': 7 * 60,
};

bool validPracticeSchedule(Record values) {
  final settings = {...practiceScheduleDefaults, ...values};
  final weekday = settings['revision_weekday'];
  return weekday is int &&
      weekday >= DateTime.monday &&
      weekday <= DateTime.sunday &&
      settings['reminders_enabled'] is bool &&
      settings['morning_enabled'] is bool &&
      [
        'morning_minute',
        'revision_minute',
        'evening_minute',
        'quiet_start',
        'quiet_end',
      ].every((key) {
        final minute = settings[key];
        return minute is int && minute >= 0 && minute < 24 * 60;
      });
}

abstract interface class PracticeStorage {
  Future<List<Record>> readAll();
  Future<void> commit(List<Record> changes);
}

class ApiPracticeStorage implements PracticeStorage {
  const ApiPracticeStorage();

  bool get includesTaxonomy => false;

  @override
  Future<List<Record>> readAll() async {
    final raw = await platform.invokeMethod<Object?>('load');
    if (raw == null) return [];
    if (raw is String) {
      return Isolate.run(() {
        final decoded = jsonDecode(raw) as List;
        return [for (final item in decoded) item as Record];
      });
    }
    if (raw is List) {
      return [
        for (final row in raw) jsonDecode(row as String) as Record,
      ];
    }
    throw const FormatException('Unexpected storage payload.');
  }

  @override
  Future<void> commit(List<Record> changes) =>
      platform.invokeMethod<void>('commit', jsonEncode(changes));
}

// JSONB may reorder object keys; compare values rather than encoded key order.
bool _sameJson(Object? a, Object? b) {
  if (a is Map && b is Map) {
    return a.length == b.length &&
        a.keys.every((key) => b.containsKey(key) && _sameJson(a[key], b[key]));
  }
  if (a is List && b is List) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (!_sameJson(a[i], b[i])) return false;
    }
    return true;
  }
  return a == b;
}

bool eligibleForPatternOfDay(Record node) {
  if (node['kind'] != 'subpattern' ||
      node['active'] != true ||
      node['track'] != 'core' ||
      (node['tier'] as int) > 3) {
    return false;
  }
  final traps = (node['traps'] as List).cast<String>();
  final references = (node['canonical'] as List).cast<Record>();
  final verified = references
      .where((item) => item['verified'] == true)
      .map((item) => (item['source'], item['source_id']))
      .toSet();
  return traps.any((trap) => trap.trim().isNotEmpty) && verified.length >= 3;
}

String newId() {
  final random = Random.secure();
  final bytes = List.generate(16, (_) => random.nextInt(256));
  bytes[6] = (bytes[6] & 15) | 64;
  bytes[8] = (bytes[8] & 63) | 128;
  final hex = bytes
      .map((byte) => byte.toRadixString(16).padLeft(2, '0'))
      .join();
  return '${hex.substring(0, 8)}-${hex.substring(8, 12)}-${hex.substring(12, 16)}-${hex.substring(16, 20)}-${hex.substring(20)}';
}

class Store {
  Store(this.seed, {required this.persist});

  final Record seed;
  final Future<void> Function(List<Record>) persist;
  final collections = <String, Map<String, Record>>{};
  Future<void> _writes = Future.value();
  List<(Record, List<String>)>? _searchIndex;
  Map<String, Record>? _nodesById;
  Map<String, List<Record>>? _childrenByParent;
  Map<String, List<Record>>? _sheetItemsBySheet;
  Map<String, List<Record>>? _problemsByNode;
  late final _searchSignals = (seed['recognition']['signals'] as List)
      .cast<Record>()
      .map(
        (signal) => (
          normalize(signal['text'] as String),
          (signal['nodes'] as List).cast<String>(),
        ),
      )
      .toList();

  static Future<Store> load({
    PracticeStorage storage = const ApiPracticeStorage(),
  }) async {
    final started = Stopwatch()..start();
    final loaded = await Future.wait<Object>([
      storage.readAll(),
      rootBundle.loadString('assets/taxonomy.json'),
      rootBundle.loadString('assets/sheets.json'),
    ]);
    final rows = loaded[0] as List<Record>;
    final seedText = loaded[1] as String;
    final sheetsText = loaded[2] as String;
    final decoded = await Isolate.run(() {
      return (
        jsonDecode(seedText) as Record,
        (jsonDecode(sheetsText) as List).cast<Record>(),
      );
    });
    final seed = decoded.$1;
    final bundled = decoded.$2;
    final store = Store(seed, persist: storage.commit);
    final syncTaxonomy =
        storage is! ApiPracticeStorage || storage.includesTaxonomy;
    if (!syncTaxonomy) {
      store._apply([
        for (final node in (seed['nodes'] as List).cast<Record>())
          store.row('taxonomy', node['id'] as String, node),
      ]);
    }
    store._apply(rows);
    await store.commit([
      if (syncTaxonomy)
        for (final node in (seed['nodes'] as List).cast<Record>())
          if (!_sameJson(store.get('taxonomy', node['id'] as String), node))
            store.row('taxonomy', node['id'] as String, node),
      for (final original in (seed['originals'] as List).cast<Record>())
        if (store.get('problems', original['id'] as String) == null)
          store.row('problems', original['id'] as String, original),
    ]);
    await store.seedSheets(bundled);
    assert(() {
      // ignore: avoid_print
      print(
        'Store.load() finished in ${started.elapsedMilliseconds}ms (${rows.length} rows)',
      );
      return true;
    }());
    return store;
  }

  Iterable<Record> entries(String bucket) => collections[bucket]?.values ?? [];
  Record? get(String bucket, String id) => collections[bucket]?[id];
  Record get preferences => {
    ...preferenceDefaults,
    ...?get('preferences', 'app'),
  };

  Future<void> setPreferences(Record updates) => write(() async {
    final values = {...preferences, ...updates};
    if (!validPreferences(values)) {
      throw const FormatException('Invalid app preferences.');
    }
    await commit([row('preferences', 'app', values)]);
  });

  Record? unmatchedPaste(String? label) {
    if (label == null || label.trim().isEmpty || label.length > 180)
      return null;
    final id = coverageKey('paste', label);
    if (get('pasted_labels', id) != null ||
        get('coverage_decisions', id) != null) {
      return null;
    }
    return row('pasted_labels', id, {'source': 'paste', 'label': label.trim()});
  }

  Iterable<Record> get nodes => _ensureNodesById().values;
  Iterable<Record> get subpatterns =>
      nodes.where((node) => node['kind'] == 'subpattern');

  Map<String, Record> _ensureNodesById() {
    if (_nodesById case final cached?) return cached;
    final built = <String, Record>{};
    for (final node in entries('taxonomy')) {
      final id = node['id'] as String;
      final override = get('edits', id);
      built[id] = override == null ? node : {...node, ...override};
    }
    for (final node in entries('custom_nodes')) {
      final id = node['id'] as String;
      final override = get('edits', id);
      built[id] = override == null ? node : {...node, ...override};
    }
    _nodesById = built;
    return built;
  }

  Record? nodeById(String id) => _ensureNodesById()[id];

  List<Record> childrenOf(String parentId, {String? kind}) {
    var cached = _childrenByParent;
    if (cached == null) {
      cached = <String, List<Record>>{};
      for (final node in _ensureNodesById().values) {
        final parent = node['parent_id'];
        if (parent is String) {
          cached.putIfAbsent(parent, () => []).add(node);
        }
      }
      _childrenByParent = cached;
    }
    final list = cached[parentId] ?? const <Record>[];
    if (kind == null) return list;
    return list.where((n) => n['kind'] == kind).toList(growable: false);
  }

  List<Record> sheetItemsFor(String sheetId) {
    var cached = _sheetItemsBySheet;
    if (cached == null) {
      cached = <String, List<Record>>{};
      for (final item in entries('sheet_items')) {
        final sid = item['sheet_id'];
        if (sid is String) {
          cached.putIfAbsent(sid, () => []).add(item);
        }
      }
      for (final entry in cached.entries) {
        final sections = <String, int>{};
        for (final section
            in (get('sheets', entry.key)?['sections'] as List? ?? [])
                .cast<String>()) {
          sections[section] = sections.length;
        }
        for (final item in entry.value) {
          final section = item['section'] as String;
          sections.putIfAbsent(section, () => sections.length);
        }
        entry.value.sort((a, b) {
          final section = sections[a['section']]!.compareTo(
            sections[b['section']]!,
          );
          if (section != 0) return section;
          final order = (a['order'] as int).compareTo(b['order'] as int);
          return order != 0
              ? order
              : (a['id'] as String).compareTo(b['id'] as String);
        });
        cached[entry.key] = List<Record>.unmodifiable(entry.value);
      }
      _sheetItemsBySheet = cached;
    }
    return cached[sheetId] ?? const <Record>[];
  }

  List<Record> problemsForNode(String nodeId) {
    var cached = _problemsByNode;
    if (cached == null) {
      cached = <String, List<Record>>{};
      for (final problem in entries('problems')) {
        final target = problem['target_subpattern_id'];
        if (target is String) {
          cached.putIfAbsent(target, () => []).add(problem);
        }
      }
      _problemsByNode = cached;
    }
    return cached[nodeId] ?? const <Record>[];
  }

  String prompt(String id) =>
      get('prompt_edits', id)?['text'] as String? ??
      seed['prompts'][id]['text'] as String;

  List<Record> generatedProblems(String nodeId) {
    final items = problemsForNode(
      nodeId,
    ).where((p) => p['batch_id'] != null).toList();
    items.sort((a, b) {
      final firstBatch = a['batch_id'] as String;
      final secondBatch = b['batch_id'] as String;
      final firstTime =
          get('batches', firstBatch)?['created_at'] as String? ?? '';
      final secondTime =
          get('batches', secondBatch)?['created_at'] as String? ?? '';
      final byTime = firstTime.compareTo(secondTime);
      if (byTime != 0) return byTime;
      final byBatch = firstBatch.compareTo(secondBatch);
      if (byBatch != 0) return byBatch;
      return (a['slot_index'] as int).compareTo(b['slot_index'] as int);
    });
    return items;
  }

  String summarizeProblem(String statement, {int maxLength = 160}) {
    final heading = RegExp(
      r'\r?\n\s*\r?\n\s*(?:#{1,6}\s+)?(?:\*\*|__)?(?:constraints?|examples?(?:\s+\d+)?|input|output|notes?)(?:\*\*|__)?\s*:?',
      caseSensitive: false,
    );
    final match = heading.firstMatch(statement);
    final lead = (match == null ? statement : statement.substring(0, match.start))
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    if (lead.isEmpty) return '';
    final sentence = RegExp(r'^(.+?[.!?])(?:\s|$)').firstMatch(lead);
    if (sentence != null && sentence[1]!.length <= maxLength) {
      return sentence[1]!;
    }
    if (lead.length <= maxLength) return lead;
    final slice = lead.substring(0, maxLength - 1);
    final lastSpace = slice.lastIndexOf(' ');
    final cut = lastSpace > maxLength ~/ 2 ? slice.substring(0, lastSpace) : slice;
    return '${cut.trimRight()}…';
  }

  String existingProblemsContext(String nodeId) {
    final existing = generatedProblems(nodeId);
    if (existing.isEmpty) return '';
    final lines = <String>[
      'Existing problems already in this sub-pattern (${existing.length} total — do NOT repeat, rename, reskin, or near-rewrite any of these):',
      for (var i = 0; i < existing.length; i++)
        (() {
          final title = (existing[i]['title'] as String? ?? '').trim();
          final summary = summarizeProblem(
            existing[i]['statement'] as String? ?? '',
          );
          return summary.isEmpty
              ? '${i + 1}. $title'
              : '${i + 1}. $title — $summary';
        })(),
    ];
    return lines.join('\n');
  }

  String generationBrief(String nodeId, {int count = 10}) {
    final node = nodes.firstWhere((n) => n['id'] == nodeId);
    final parent = nodes.firstWhere((n) => n['id'] == node['parent_id']);
    final references = (node['canonical'] as List? ?? [])
        .cast<Record>()
        .where((r) => r['verified'] == true)
        .toList();
    return 'Required target context:\n${const JsonEncoder.withIndent('  ').convert({
          'subpattern_id': nodeId,
          'subpattern': node['name'],
          'pattern': parent['name'],
          'definition': node['definition'],
          'recognition_signals': node['signals'],
          'brute_force': node['brute_force'],
          'optimization': node['optimization'],
          'traps_to_avoid': node['traps'],
          'linked_canonical_references': references.map((r) => {
            for (final key in ['source', 'source_id', 'title', 'url'])
              if (r[key] != null) key: r[key],
          }).toList(),
        })}\n'
        'All $count problems must use this exact subpattern as their intended primary approach. '
        'Use linked canonical references to calibrate the algorithmic structure and constraints; write original statements rather than copying them. '
        'A reference may use several techniques: reproduce only the part that matches this exact definition, not every related technique in that reference. '
        'Vary the stories and difficulty without changing the primary subpattern. Do not include an unrelated trap or a problem whose intended primary approach is different, even if an earlier template requests one. '
        'Check each problem against the definition, signals, and references before returning it; replace ambiguous or mismatched problems. '
        'Each problem must include exactly three distinct checked input/output examples with explanations, including an edge case. '
        'Do not invent LeetCode links, claim to have verified pages you could not access, or claim a measured accuracy percentage. Keep solution hints out of the learner-facing statements.';
  }

  String generationPrompt(
    String nodeId,
    String batch, {
    bool? includeExisting,
    int followUpCount = 5,
  }) {
    final node = nodes.firstWhere((n) => n['id'] == nodeId);
    final parent = nodes.firstWhere((n) => n['id'] == node['parent_id']);
    final existing = generatedProblems(nodeId);
    final useFollowUp =
        (includeExisting ?? existing.isNotEmpty) && existing.isNotEmpty;
    if (!useFollowUp) {
      final text = prompt('T1')
          .replaceAll('{{subpattern}}', node['name'] as String)
          .replaceAll('{{pattern}}', parent['name'] as String)
          .replaceAll('{{batch}}', batch);
      return '$text\n\n${generationBrief(nodeId)}';
    }
    final header =
        'Create $followUpCount new original story-style coding problems for ${node['name']} within ${parent['name']}. '
        'These are additional practice problems for a sub-pattern that already has ${existing.length} saved problem${existing.length == 1 ? '' : 's'}. '
        'Do NOT repeat, rename, reskin, or near-rewrite any existing problem listed below. '
        'Use fresh scenarios, distinct twists within the exact same subpattern, and vary difficulty across medium variations, boundary-case challenges, and at least one harder timed problem. '
        'Every intended solution must use this same primary subpattern; do not substitute an unrelated trap or a different algorithm. '
        'Use TITLE: on the first line and DESCRIPTION: before the statement, input, output, constraints, and exactly three checked examples. '
        'For each example, show its input, output, and a brief explanation of why that output follows from the input. '
        'Use three distinct cases that demonstrate the problem behavior, including a boundary or edge case. '
        'Do not give hints or solutions. Separate problems with a line containing only =====. '
        'After each statement include a NOTES: section with a blank return-log template containing BATCH: $batch, SLOT: (1–$followUpCount), RECOGNITION:, TIME:, RESULT:, HINTS:, CONFIDENCE:, LANGUAGE:, CODE:, and NOTES:. '
        'Keep that template inside a fenced text block. The app will assign a PROBLEM_ID after import.';
    return '$header\n\n${existingProblemsContext(nodeId)}\n\n${generationBrief(nodeId, count: followUpCount)}';
  }

  bool isLocalNode(String id) => get('custom_nodes', id) != null;

  Future<void> createSubpattern(
    String parent,
    String title, {
    String? definition,
    Record? coverageItem,
  }) => write(() async {
    final pattern = get('taxonomy', parent);
    if (pattern == null ||
        pattern['kind'] != 'pattern' ||
        title.trim().isEmpty) {
      throw const FormatException(
        'Choose an existing pattern and enter a name.',
      );
    }
    final id = '$parent.LOCAL-${newId()}';
    final decision = coverageItem == null
        ? null
        : {
            'id': coverageKey(coverageItem['source'], coverageItem['label']),
            'source': coverageItem['source'],
            'label': coverageItem['label'],
            'status': 'mapped',
            'node_id': id,
          };
    if (decision != null &&
        !validCoverageDecision(decision, (node) => node == id)) {
      throw const FormatException('Choose a valid label to map.');
    }
    await commit([
      row('custom_nodes', id, {
        'id': id,
        'name': title.trim(),
        'slug': id.toLowerCase().replaceAll('.', '-'),
        'definition': nonEmpty(definition) ?? title.trim(),
        'kind': 'subpattern',
        'parent_id': parent,
        'tier': pattern['tier'],
        'active': true,
        'track': pattern['track'],
        'signals': [title.trim()],
        'aliases': <String>[],
        'prerequisites': <String>[],
        'canonical': <Record>[],
        'traps': <String>[],
      }),
      if (decision != null)
        row('coverage_decisions', decision['id'] as String, decision),
    ]);
  });

  Future<void> editProblem(String id, String title, String statement) async {
    final saved = get('problems', id);
    if (saved == null || title.trim().isEmpty || statement.trim().isEmpty) {
      throw const FormatException('A title and statement are required.');
    }
    await commit([
      row('problems', id, {
        ...saved,
        'title': title.trim(),
        'statement': statement.trim(),
        'catalogue_only': false,
      }),
    ]);
  }

  Future<void> recordProblemExposure(String id) async {
    if (get('problem_exposures', id) != null) return;
    await write(() async {
      if (get('problems', id) != null && get('problem_exposures', id) == null) {
        await commit([
          row('problem_exposures', id, {'id': id, 'problem_id': id}),
        ]);
      }
    });
  }

  Record row(String bucket, String id, Record? data) => {
    'bucket': bucket,
    'id': id,
    'data': data,
  };

  void _apply(Iterable<Record> changes) {
    for (final item in changes) {
      final bucketName = item['bucket'] as String;
      final bucket = collections.putIfAbsent(bucketName, () => {});
      if (const {
        'taxonomy',
        'custom_nodes',
        'edits',
      }.contains(bucketName)) {
        _searchIndex = null;
        _nodesById = null;
        _childrenByParent = null;
      } else if (const {'sheet_items', 'sheets'}.contains(bucketName)) {
        _sheetItemsBySheet = null;
      } else if (bucketName == 'problems') {
        _problemsByNode = null;
      }
      final id = item['id'] as String;
      final data = item['data'] as Record?;
      if (data == null) {
        bucket.remove(id);
      } else {
        bucket[id] = data;
      }
    }
  }

  Future<void> commit(List<Record> changes) async {
    if (changes.isEmpty) return;
    await persist(changes);
    _apply(changes);
  }

  Future<T> write<T>(FutureOr<T> Function() operation) {
    final result = _writes.then((_) => operation());
    _writes = result.then<void>((_) {}, onError: (Object _, StackTrace _) {});
    return result;
  }

  Future<void> seedSheets(List<Record> bundled) => write(() async {
    for (final sheet in bundled) {
      final id = sheet['id'] as String;
      final existingSheet = get('sheets', id);
      final hasItems = entries('sheet_items').any(
        (item) => item['sheet_id'] == id,
      );
      if (existingSheet != null && hasItems) {
        await _refreshSheetMappings(sheet);
        continue;
      }
      if ((sheet['items'] as List).isEmpty) {
        if (existingSheet != null) continue;
        final job = newId();
        await commit([
          row('sheets', id, {...sheet, 'bundled': true}..remove('items')),
          row('jobs', job, {
            'id': job,
            'origin': 'sheet_seed',
            'sheets': [sheet['name']],
            'imported': 0,
            'created_at': DateTime.now().toUtc().toIso8601String(),
          }),
        ]);
      } else {
        final input = parseSheets(jsonEncode(sheet)).single;
        await _importSheets([input], seedId: id);
      }
    }
  });

  Future<void> _refreshSheetMappings(Record sheet) async {
    final labelsByProblem = <String, List<String>>{
      for (final item in (sheet['items'] as List).cast<Record>())
        for (final key in problemKeys(item))
          key: patternIds(item['pattern_ids']),
    };
    final changes = <Record>[];
    for (final membership in entries('sheet_items')) {
      if (membership['sheet_id'] != sheet['id'] ||
          membership['bundled'] != true)
        continue;
      final problem = get('problems', membership['problem_id'] as String);
      if (problem == null) continue;
      final labels = problemKeys(
        problem,
      ).map((key) => labelsByProblem[key]).nonNulls.firstOrNull;
      if (labels == null) continue;
      final updated = _withBundledLabels(membership, labels);
      if (!_sameJson(updated, membership)) {
        changes.add(row('sheet_items', membership['id'] as String, updated));
      }
    }
    await commit(changes);
  }

  Record _withBundledLabels(Record membership, List<String> labels) {
    final previous = patternIds(membership['bundled_pattern_ids']);
    if (labels.isEmpty && previous.isEmpty) return membership;
    final local = patternIds(
      membership['pattern_ids'],
    ).where((id) => !previous.contains(id));
    return {
      ...membership,
      if (membership['pattern_edited'] != true)
        'pattern_ids': {...local, ...labels}.toList(),
      'bundled_pattern_ids': labels,
    };
  }

  Future<void> updateSheetPatterns(String id, List<String> labels) =>
      write(() async {
        final item = get('sheet_items', id);
        if (item == null ||
            labels.toSet().length != labels.length ||
            !labels.every(validSubpattern)) {
          throw const FormatException('Choose distinct taxonomy sub-patterns.');
        }
        await commit([
          row('sheet_items', id, {
            ...item,
            'pattern_ids': labels,
            'pattern_edited': true,
          }),
        ]);
      });

  Future<int> importSheetFile(String raw, {String? name}) => write(() async {
    try {
      return await _importSheets(parseSheets(raw, fallbackName: name));
    } catch (error) {
      final id = newId();
      await commit([
        row('jobs', id, {
          'id': id,
          'origin': 'sheet_import',
          'failed': 1,
          'error': error.toString(),
          'created_at': DateTime.now().toUtc().toIso8601String(),
        }),
      ]);
      rethrow;
    }
  });

  Future<void> updateSheetItem(
    String id,
    String section,
    String? topic,
    int? order,
  ) => write(() async {
    final item = get('sheet_items', id);
    if (item == null || section.trim().isEmpty || order == null || order < 0) {
      throw const FormatException('Enter a section and a non-negative order.');
    }
    await commit([
      row('sheet_items', id, {
        ...item,
        'section': section.trim(),
        'subsection': nonEmpty(topic),
        'order': order,
        'placement_edited': true,
      }),
    ]);
  });

  Future<int> _importSheets(List<SheetInput> inputs, {String? seedId}) async {
    final changes = <Record>[];
    final problems = {
      for (final p in entries('problems')) p['id'] as String: p,
    };
    final byKey = <String, Record>{
      for (final p in problems.values)
        if ((p['id'] as String).startsWith('external:'))
          for (final key in problemKeys(p)) key: p,
    };
    final mappedNodes = subpatterns.map((n) => n['id']).toSet();
    var inserted = 0;
    var skipped = 0;
    for (final input in inputs) {
      final sameName = entries('sheets')
          .where(
            (existing) =>
                (existing['name'] as String).toLowerCase() ==
                input.name.toLowerCase(),
          )
          .firstOrNull;
      final sheetId =
          seedId ??
          sameName?['id'] as String? ??
          'custom:${input.name.trim().toLowerCase()}';
      if (get('sheets', sheetId) == null) {
        changes.add(
          row('sheets', sheetId, {
            ...input.metadata,
            'id': sheetId,
            'name': input.name,
            'bundled': seedId != null,
          }),
        );
      }
      final memberships = <String>{
        for (final item in entries('sheet_items'))
          if (item['sheet_id'] == sheetId) item['problem_id'] as String,
      };
      for (final item in input.items) {
        final labels = (item['pattern_ids'] as List)
            .cast<String>()
            .toSet()
            .toList();
        if (labels.any((label) => !mappedNodes.contains(label))) {
          throw FormatException('Unknown sub-pattern in ${item['title']}.');
        }
        final keys = problemKeys(item);
        final exact = keys
            .map((key) => byKey[key])
            .whereType<Record>()
            .firstOrNull;
        final id =
            exact?['id'] as String? ??
            (keys.isEmpty
                ? jsonEncode([
                    'sheet',
                    sheetId,
                    (item['title'] as String).toLowerCase(),
                  ])
                : 'external:${keys.first}');
        if (memberships.contains(id)) {
          skipped++;
          continue;
        }
        final old = problems[id];
        final importedStatement = nonEmpty(item['statement']);
        final hasStatement =
            nonEmpty(old?['statement']) != null || importedStatement != null;
        final problem = <String, dynamic>{
          ...?old,
          'id': id,
          'catalogue_only': hasStatement
              ? false
              : (old?['catalogue_only'] ?? (old == null)),
          for (final key in [
            'source',
            'source_id',
            'title',
            'url',
            'difficulty',
            'tags',
          ])
            key: old?[key] ?? item[key],
          if (nonEmpty(old?['statement']) == null && importedStatement != null)
            'statement': importedStatement,
          if ((old?['rating'] ?? item['rating']) case final int rating)
            'rating': rating,
        };
        if (old == null || !_sameJson(old, problem)) {
          problems[id] = problem;
          changes.add(row('problems', id, problem));
        }
        for (final key in problemKeys(problem)) {
          byKey[key] = problem;
        }
        memberships.add(id);
        final membershipId = jsonEncode([sheetId, id]);
        changes.add(
          row('sheet_items', membershipId, {
            'id': membershipId,
            'sheet_id': sheetId,
            'problem_id': id,
            'section': item['section'],
            'subsection': item['subsection'],
            'order': item['order'],
            'pattern_ids': labels,
            'bundled': seedId != null,
            if (seedId != null && labels.isNotEmpty)
              'bundled_pattern_ids': labels,
          }),
        );
        inserted++;
      }
    }
    final job = newId();
    changes.add(
      row('jobs', job, {
        'id': job,
        'origin': seedId == null ? 'sheet_import' : 'sheet_seed',
        'sheets': inputs.map((s) => s.name).toList(),
        'imported': inserted,
        'skipped': skipped,
        'created_at': DateTime.now().toUtc().toIso8601String(),
      }),
    );
    await commit(changes);
    return inserted;
  }

  bool validSubpattern(String id) =>
      subpatterns.any((node) => node['id'] == id);

  List<Record> search(String input) {
    final query = normalize(input);
    if (query.isEmpty) return [];
    final matchedSignals = _searchSignals
        .where((signal) => signal.$1.contains(query))
        .expand((signal) => signal.$2)
        .toSet();
    final matches = <(Record, int)>[];
    final index = _searchIndex ??= [
      for (final node in nodes)
        (
          node,
          <String>[
            node['id'],
            node['name'],
            node['slug'],
            ...(node['aliases'] as List).cast<String>(),
            ...(node['signals'] as List).cast<String>(),
          ].map(normalize).toList(),
        ),
    ];
    for (final (node, words) in index) {
      var score = 0;
      for (final candidate in words) {
        if (candidate == query) {
          score += 8;
        } else if (candidate.contains(query)) {
          score += 2;
        }
      }
      if (matchedSignals.contains(node['id'])) score += 1;
      if (score > 0) matches.add((node, score));
    }
    matches.sort((a, b) => b.$2.compareTo(a.$2));
    return matches.map((entry) => entry.$1).take(60).toList();
  }

  String? matchSubpattern(String label, {String? pattern}) {
    final query = normalize(label);
    if (query.isEmpty) return null;
    final parent = normalize(pattern ?? '');
    final matchingParents = nodes
        .where(
          (n) =>
              n['kind'] == 'pattern' &&
              [
                n['name'],
                n['id'],
                n['slug'],
              ].any((v) => normalize(v as String) == parent),
        )
        .map((n) => n['id'])
        .toSet();
    final candidates = subpatterns.where(
      (node) =>
          matchingParents.isEmpty ||
          matchingParents.contains(node['parent_id']),
    );
    final exact = candidates
        .where(
          (node) => [
            node['name'],
            node['id'],
            node['slug'],
            ...node['aliases'],
          ].any((value) => normalize(value as String) == query),
        )
        .toList();
    if (exact.length == 1) return exact.single['id'] as String;
    if (exact.isEmpty && query.length >= 8) {
      final near = candidates
          .where(
            (node) => [
              node['name'],
              ...node['aliases'],
            ].any((name) => oneEditApart(normalize(name as String), query)),
          )
          .toList();
      if (near.length == 1) return near.single['id'] as String;
    }
    return null;
  }

  List<Record> suggest(PasteDraft draft) {
    final text = '${draft.title} ${draft.statement}'.toLowerCase();
    final scores = <String, int>{};
    final signals = seed['recognition']['signals'] as List;
    for (final signal in signals) {
      final phrases = RegExp(r'"([^"]+)"')
          .allMatches(signal['text'] as String)
          .map((m) => m[1]!.toLowerCase())
          .where((m) => m.length >= 4);
      final count = phrases.where(text.contains).length;
      if (count == 0) continue;
      for (final node in subpatterns) {
        final targets = signal['nodes'] as List;
        if (targets.contains(node['id']) ||
            targets.contains(node['parent_id'])) {
          final id = node['id'] as String;
          scores[id] = (scores[id] ?? 0) + count;
        }
      }
    }
    final ranked = scores.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    return ranked.take(5).map((entry) => get('taxonomy', entry.key)!).toList();
  }

  String status(String id) {
    final override = get('status', id)?['value'] as String?;
    if (override != null) return override;
    final history = entries(
      'attempts',
    ).where((attempt) => attempt['subpattern_id'] == id).toList();
    if (history.isEmpty) return 'Not started';
    final unaided = history
        .where(
          (attempt) => attempt['result'] == 'solved' && attempt['hints'] == 0,
        )
        .toList();
    final latest = history.reduce((first, second) {
      final day = (attemptDay(first) ?? '').compareTo(attemptDay(second) ?? '');
      if (day != 0) return day > 0 ? first : second;
      final firstTime = recordTime(first, 'created_at');
      final secondTime = recordTime(second, 'created_at');
      return firstTime != null &&
              (secondTime == null || firstTime.isAfter(secondTime))
          ? first
          : second;
    });
    if (unaided.length >= 3 && (latest['confidence'] as int? ?? 0) >= 4)
      return 'Confident';
    if (unaided.isNotEmpty) return 'Practicing';
    return 'Learning';
  }

  List<Record> history(String problemId) =>
      entries('attempts').where((a) => a['problem_id'] == problemId).toList()
        ..sort(
          (a, b) =>
              (b['created_at'] as String).compareTo(a['created_at'] as String),
        );

  Iterable<Record> revisionAttempts(String id) =>
      entries('attempts').where((a) => a['revision_id'] == id);

  bool revisionOpen(Record revision, String day) {
    final started = revision['scheduled_day'] as String;
    return day.compareTo(started) >= 0 &&
        revisionIsOpen(
          revision['id'] as String,
          day,
          revisionAttempts(revision['id'] as String).length,
          (revision['items'] as List).length,
        );
  }

  Future<void> saveAttempt(
    Record problem,
    Record attempt, {
    String? unmatchedLabel,
  }) => write(() async {
    final nodeId = attempt['subpattern_id'] as String;
    if (!validSubpattern(nodeId))
      throw const FormatException('Select a valid primary sub-pattern.');
    final secondary = (attempt['secondary'] as List).cast<String>();
    if (secondary.contains(nodeId) ||
        secondary.toSet().length != secondary.length ||
        secondary.any((id) => !validSubpattern(id))) {
      throw const FormatException('Select distinct secondary sub-patterns.');
    }
    if (get('attempts', attempt['id'] as String) != null) return;
    if (attempt['problem_id'] != problem['id'])
      throw const FormatException('Problem reference mismatch.');
    final encounter = attempt['surprise_id'];
    if (encounter != null &&
        entries('attempts').any((saved) => saved['surprise_id'] == encounter)) {
      throw const FormatException(
        'This Surprise already has a submitted attempt.',
      );
    }
    final revisionId = attempt['revision_id'];
    final revisionNode = attempt['revision_node'];
    if (revisionId != null || revisionNode != null) {
      final revision = revisionId is String
          ? get('revisions', revisionId)
          : null;
      final day = attemptDay(attempt);
      final target = (revision?['items'] as List? ?? [])
          .cast<Record>()
          .where((item) => item['node_id'] == revisionNode)
          .firstOrNull;
      if (revision == null ||
          day == null ||
          !revisionOpen(revision, day) ||
          target?['problem_id'] != problem['id'] ||
          revisionAttempts(
            revisionId as String,
          ).any((saved) => saved['revision_node'] == revisionNode)) {
        throw const FormatException(
          'This revision target is unavailable or already logged.',
        );
      }
    }
    final blindId = attempt['blind_id'];
    if (blindId != null) {
      final session = blindId is String ? get('blind_sessions', blindId) : null;
      if (session == null ||
          session['problem_id'] != problem['id'] ||
          session['guess_at'] == null ||
          session['skipped'] == true ||
          attempt['recognition_mode'] != 'blind' ||
          attempt['guess_before_hint'] != true ||
          attempt['guessed_node_id'] != session['guess'] ||
          attempt['recognition_seconds'] != session['guess_seconds'] ||
          entries('attempts').any((saved) => saved['blind_id'] == blindId)) {
        throw const FormatException(
          'This blind attempt is unavailable or already logged.',
        );
      }
    }
    final current = get('problems', problem['id'] as String);
    final updated = {...?current, ...problem};
    if (current?['catalogue_only'] == true &&
        jsonEncode(current) != jsonEncode(updated)) {
      updated['catalogue_only'] = false;
    }
    await commit([
      row('problems', problem['id'] as String, updated),
      row('attempts', attempt['id'] as String, attempt),
      if (unmatchedPaste(unmatchedLabel) case final unmatched?) unmatched,
    ]);
  });

  Future<void> editAttempt(Record replacement) => write(() async {
    final id = replacement['id'] as String;
    final previous = get('attempts', id);
    if (previous == null ||
        replacement['problem_id'] != previous['problem_id'] ||
        replacement['revision_id'] != previous['revision_id'] ||
        replacement['revision_node'] != previous['revision_node'] ||
        replacement['blind_id'] != previous['blind_id'] ||
        (previous['blind_id'] != null &&
            (replacement['recognition_seconds'] !=
                    previous['recognition_seconds'] ||
                replacement['guessed_node_id'] !=
                    previous['guessed_node_id'])) ||
        replacement['raw_paste'] != previous['raw_paste'] ||
        !validSubpattern(replacement['subpattern_id'] as String)) {
      throw const FormatException('Invalid attempt edit.');
    }
    await commit([row('attempts', id, replacement)]);
  });

  Future<void> importBatch(
    String id,
    String node,
    List<Record> problems,
    String origin,
    String raw,
  ) async {
    if (!validSubpattern(node) || problems.isEmpty || problems.length > 10) {
      throw const FormatException(
        'Choose a sub-pattern and between one and ten valid problems.',
      );
    }
    if (get('batches', id) != null) return;
    final slots = <int>{};
    final items = <Record>[];
    for (final problem in problems) {
      final slot = problem['slot_index'] as int;
      if (slot < 1 ||
          slot > 10 ||
          !slots.add(slot) ||
          (problem['title'] as String).trim().isEmpty ||
          (problem['statement'] as String).trim().isEmpty) {
        throw const FormatException(
          'Each problem needs a unique slot, title, and statement.',
        );
      }
      items.add({
        ...problem,
        'id': '$id:$slot',
        'source': 'generated',
        'target_subpattern_id': node,
        'batch_id': id,
      });
    }
    await commit([
      for (final item in items) row('problems', item['id'] as String, item),
      row('batches', id, {
        'id': id,
        'node_id': node,
        'created_at': DateTime.now().toUtc().toIso8601String(),
      }),
      row('jobs', id, {
        'id': id,
        'origin': origin,
        'imported': items.length,
        'raw': raw,
      }),
    ]);
  }

  String exportJson() => const JsonEncoder.withIndent('  ').convert({
    'version': 1,
    for (final bucket in privateCollections)
      bucket: collections[bucket] ?? <String, Record>{},
  });

  String exportAttemptsCsv() {
    const columns = [
      'id',
      'problem_id',
      'title',
      'source',
      'source_id',
      'url',
      'created_at',
      'local_day',
      'subpattern_id',
      'secondary',
      'topic',
      'difficulty',
      'result',
      'context',
      'language',
      'recognition_seconds',
      'solve_seconds',
      'hints',
      'confidence',
      'brute_first',
      'time_complexity',
      'space_complexity',
      'code',
      'notes',
      'mistakes',
      'raw_paste',
    ];
    return csvRows([
      columns,
      for (final attempt in entries('attempts'))
        _attemptCsvRow(columns, attempt),
    ]);
  }

  Iterable<Object?> _attemptCsvRow(List<String> columns, Record attempt) {
    final problem = get('problems', attempt['problem_id'] as String) ?? {};
    final values = {...problem, ...attempt};
    return columns.map((column) {
      final value = values[column];
      return value is List || value is Map ? jsonEncode(value) : value;
    });
  }

  Future<void> restore(String text) => write(() async {
    final backup = jsonDecode(text) as Record;
    if (backup['version'] != 1) {
      throw const FormatException('Unsupported backup version.');
    }
    final changes = <Record>[];
    final problems = backup['problems'] as Record? ?? {};
    final customs = backup['custom_nodes'] as Record? ?? {};
    final validNodes = {...nodes.map((node) => node['id']), ...customs.keys};
    bool validLabel(dynamic id) =>
        id is String && (validSubpattern(id) || customs.containsKey(id));
    bool references(String bucket, dynamic id) =>
        id is String &&
        ((backup[bucket] as Record?)?.containsKey(id) == true ||
            get(bucket, id) != null);
    Record? restoredRecord(String bucket, String id) =>
        (backup[bucket] as Record?)?[id] as Record? ?? get(bucket, id);
    final revisionLinks = <(Object?, Object?), String>{
      for (final attempt in entries('attempts'))
        if (attempt['revision_id'] != null)
          (attempt['revision_id'], attempt['revision_node']):
              attempt['id'] as String,
    };
    final blindLinks = <Object?, String>{
      for (final a in entries('attempts'))
        if (a['blind_id'] != null) a['blind_id']: a['id'] as String,
    };
    for (final bucket in privateCollections) {
      final records = backup[bucket] as Record? ?? {};
      for (final item in records.entries) {
        var value = item.value as Record;
        final existing = get(bucket, item.key);
        if (bucket == 'sheet_items' &&
            existing?['bundled'] == true &&
            value['bundled'] == true &&
            existing?['problem_id'] == value['problem_id']) {
          value = _withBundledLabels(
            value,
            patternIds(existing?['bundled_pattern_ids']),
          );
        }
        if (bucket == 'attempts') {
          if (value['problem_id'] is! String ||
              !validLabel(value['subpattern_id']) ||
              !problems.containsKey(value['problem_id']) &&
                  get('problems', value['problem_id'] as String) == null ||
              value['created_at'] is! String ||
              DateTime.tryParse(value['created_at'] as String) == null ||
              ![
                'solved',
                'solved_with_hints',
                'needed_solution',
                'abandoned',
              ].contains(value['result']) ||
              value['secondary'] is! List ||
              !(value['secondary'] as List).every(validLabel) ||
              value['mistakes'] != null &&
                  (value['mistakes'] is! List ||
                      !(value['mistakes'] as List).every(
                        (m) =>
                            m is Record &&
                            m['text'] is String &&
                            m['category'] is String,
                      ))) {
            throw const FormatException(
              'The backup contains an invalid attempt.',
            );
          }
          final revisionId = value['revision_id'];
          final revisionNode = value['revision_node'];
          if (revisionId != null || revisionNode != null) {
            final revision = revisionId is String
                ? restoredRecord('revisions', revisionId)
                : null;
            final links = revision?['items'];
            if (links is! List ||
                !links.any(
                  (target) =>
                      target is Record &&
                      target['node_id'] == revisionNode &&
                      target['problem_id'] == value['problem_id'],
                ) ||
                revisionLinks.putIfAbsent((
                      revisionId,
                      revisionNode,
                    ), () => item.key) !=
                    item.key) {
              throw const FormatException(
                'The backup contains an invalid revision attempt.',
              );
            }
          }
          if (value['blind_id'] != null && value['blind_id'] is! String) {
            throw const FormatException(
              'The backup contains an invalid blind attempt.',
            );
          }
          if (value['blind_id'] case final String id) {
            final session = restoredRecord('blind_sessions', id);
            if (session == null ||
                session['problem_id'] != value['problem_id'] ||
                session['guess_at'] == null ||
                session['guess'] != value['guessed_node_id'] ||
                value['recognition_mode'] != 'blind' ||
                value['guess_before_hint'] != true ||
                session['guess_seconds'] != value['recognition_seconds'] ||
                blindLinks.putIfAbsent(id, () => item.key) != item.key) {
              throw const FormatException(
                'The backup contains an invalid blind attempt.',
              );
            }
          }
        } else if (bucket == 'problems' &&
            (value['title'] is! String ||
                value['statement'] is! String && value['statement'] != null)) {
          throw const FormatException(
            'The backup contains an invalid problem.',
          );
        } else if (bucket == 'batches' &&
            (!validLabel(value['node_id']) || value['created_at'] is! String)) {
          throw const FormatException(
            'The backup contains an invalid practice set.',
          );
        } else if (bucket == 'custom_nodes') {
          final parent = value['parent_id'];
          if (parent is! String ||
              get('taxonomy', parent)?['kind'] != 'pattern' ||
              !item.key.startsWith('$parent.LOCAL-') ||
              value['kind'] != 'subpattern' ||
              value['name'] is! String ||
              value['slug'] is! String ||
              value['definition'] is! String ||
              value['tier'] is! int ||
              ![
                'signals',
                'aliases',
                'prerequisites',
                'canonical',
                'traps',
              ].every((key) => value[key] is List)) {
            throw const FormatException(
              'The backup contains an invalid local sub-pattern.',
            );
          }
        } else if (bucket == 'edits' &&
            !value.entries.every(
              (field) =>
                  editableNodeFields.contains(field.key) &&
                  (['signals', 'traps', 'aliases'].contains(field.key)
                      ? field.value is List &&
                            (field.value as List).every((v) => v is String)
                      : field.value is String),
            )) {
          throw const FormatException(
            'The backup contains an invalid taxonomy edit.',
          );
        } else if (bucket == 'status' && !statuses.contains(value['value'])) {
          throw const FormatException(
            'The backup contains an invalid progress status.',
          );
        } else if (bucket == 'prompt_edits' &&
            (!(seed['prompts'] as Record).containsKey(item.key) ||
                value['text'] is! String)) {
          throw const FormatException(
            'The backup contains an invalid prompt override.',
          );
        }
        if (bucket == 'preferences') {
          if (item.key != 'app' ||
              !validPreferences({...preferenceDefaults, ...value})) {
            throw const FormatException(
              'The backup contains invalid app preferences.',
            );
          }
        } else if (bucket == 'pasted_labels') {
          final label = value['label'];
          if (value['source'] != 'paste' ||
              label is! String ||
              label.trim().isEmpty ||
              label.length > 180 ||
              item.key != coverageKey('paste', label)) {
            throw const FormatException(
              'The backup contains an invalid pasted label.',
            );
          }
        } else if (bucket == 'coverage_cache') {
          if (item.key != 'latest' ||
              value['id'] != item.key ||
              !validCoverageReport(value)) {
            throw const FormatException(
              'The backup contains an invalid coverage report.',
            );
          }
        } else if (bucket == 'coverage_decisions') {
          if (value['id'] != item.key ||
              !validCoverageDecision(value, validLabel)) {
            throw const FormatException(
              'The backup contains an invalid coverage decision.',
            );
          }
        } else if (bucket == 'llm_calls') {
          if (value['id'] != item.key ||
              recordTime(value, 'created_at') == null ||
              value['response_hash'] is! String ||
              !RegExp(
                r'^[a-f0-9]{64}$',
              ).hasMatch(value['response_hash'] as String)) {
            throw const FormatException(
              'The backup contains invalid AI call metadata.',
            );
          }
        } else if (bucket == 'problem_exposures') {
          if (value['id'] != item.key ||
              value['problem_id'] != item.key ||
              !references('problems', item.key)) {
            throw const FormatException(
              'The backup contains an invalid problem exposure.',
            );
          }
        } else if (bucket == 'weekly_reports') {
          final report = value['data'];
          if (value['id'] != item.key ||
              !validLocalDay(item.key) ||
              DateTime.parse(item.key).weekday != DateTime.sunday ||
              report is! Record ||
              report['version'] != 1 ||
              report['period_start'] != shiftDay(item.key, -7) ||
              report['period_end'] != shiftDay(item.key, -1) ||
              value['markdown'] is! String) {
            throw const FormatException(
              'The backup contains an invalid weekly report.',
            );
          }
        } else if (bucket == 'blind_sessions') {
          final seconds = value['guess_seconds'];
          if (value['id'] != item.key ||
              !references('problems', value['problem_id']) ||
              recordTime(value, 'shown_at') == null ||
              (value['guess'] != null && !validLabel(value['guess'])) ||
              (value['guess_at'] != null &&
                  (recordTime(value, 'guess_at') == null ||
                      seconds is! int ||
                      seconds < 0))) {
            throw const FormatException(
              'The backup contains an invalid blind session.',
            );
          }
        } else if (bucket == 'revisions') {
          final scheduled = value['scheduled_day'];
          final targets = value['items'];
          final labels = <String>{};
          final assignedProblems = <String>{};
          if (value['id'] != item.key ||
              !validLocalDay(item.key) ||
              weekStart(item.key) != item.key ||
              !validLocalDay(scheduled) ||
              weekStart(scheduled as String) != item.key ||
              targets is! List ||
              targets.isEmpty ||
              targets.length > 5 ||
              !targets.every((target) {
                if (target is! Record ||
                    !validLabel(target['node_id']) ||
                    !labels.add(target['node_id'] as String)) {
                  return false;
                }
                final problem = target['problem_id'];
                final mode = target['mode'];
                return (mode == 'fresh' || mode == 'resurface') &&
                    (problem == null
                        ? mode == 'fresh'
                        : references('problems', problem) &&
                              assignedProblems.add(problem as String));
              })) {
            throw const FormatException(
              'The backup contains an invalid revision.',
            );
          }
        } else if (phaseTwoCollections.contains(bucket)) {
          final valid = switch (bucket) {
            'sheets' => value['name'] is String,
            'sheet_items' =>
              references('sheets', value['sheet_id']) &&
                  references('problems', value['problem_id']) &&
                  value['section'] is String &&
                  value['order'] is int &&
                  value['pattern_ids'] is List &&
                  (value['pattern_ids'] as List).every(validLabel),
            'daily_settings' =>
              validPracticeSchedule(value) &&
                  ['A', 'B', 'AB', 'ABC'].contains(value['goal']) &&
                  value['freezes'] is int &&
                  value['grace'] is bool &&
                  value['cooldown'] is int &&
                  (value['cooldown'] as int) >= 0 &&
                  (value['focus_node'] == null ||
                      validLabel(value['focus_node'])) &&
                  (value['active_sheet'] == null ||
                      references('sheets', value['active_sheet'])),
            'daily_cards' =>
              value['items'] is Record &&
                  ['A', 'B', 'AB', 'ABC'].contains(value['goal']) &&
                  value['deadline'] is String &&
                  DateTime.tryParse(value['deadline'] as String) != null &&
                  ['A', 'B', 'C'].every((slot) {
                    final item = (value['items'] as Record)[slot];
                    return item is Record &&
                        (item['node_id'] == null ||
                            validLabel(item['node_id'])) &&
                        (item['problem_id'] == null ||
                            references('problems', item['problem_id']));
                  }),
            'surprise_events' =>
              references('problems', value['problem_id']) &&
                  references('daily_cards', value['day']) &&
                  validLabel(value['node_id']) &&
                  (value['guess'] == null || validLabel(value['guess'])) &&
                  value['shown_at'] is String &&
                  DateTime.tryParse(value['shown_at'] as String) != null &&
                  [
                    'any',
                    'samePattern',
                    'weakSpots',
                    'oldFriends',
                    'hard',
                  ].contains(value['mode']),
            'recognition_drills' =>
              references('daily_cards', value['day']) &&
                  validLabel(value['node_id']) &&
                  value['choices'] is List &&
                  (value['choices'] as List).length == 3 &&
                  (value['choices'] as List).every(
                    (option) =>
                        option is Record &&
                        option['text'] is String &&
                        validLabel(option['node_id']),
                  ) &&
                  value['answer'] is int &&
                  (value['answer'] as int) >= 0 &&
                  (value['answer'] as int) < 3 &&
                  value['opened_at'] is String &&
                  DateTime.tryParse(value['opened_at'] as String) != null,
            _ => false,
          };
          if (!valid || value['id'] != item.key) {
            throw FormatException(
              'The backup contains an invalid $bucket record.',
            );
          }
        } else if (bucket == 'custom_nodes' ||
            bucket == 'problems' ||
            bucket == 'attempts' ||
            bucket == 'jobs' ||
            bucket == 'batches') {
          if (value['id'] != item.key) {
            throw const FormatException('Backup ID mismatch.');
          }
        } else if (bucket != 'prompt_edits' && !validNodes.contains(item.key)) {
          throw const FormatException(
            'The backup refers to an unknown taxonomy node.',
          );
        }
        if (existing != null && jsonEncode(existing) != jsonEncode(value)) {
          if (bucket == 'problems' &&
              existing['catalogue_only'] == true &&
              problemKeys(existing).any(problemKeys(value).contains)) {
            changes.add(row(bucket, item.key, {...existing, ...value}));
          } else if (bucket == 'sheet_items' &&
              existing['bundled'] == true &&
              value['bundled'] == true &&
              existing['sheet_id'] == value['sheet_id'] &&
              existing['problem_id'] == value['problem_id']) {
            final merged = {...existing};
            for (final group in const {
              'placement_edited': ['section', 'subsection', 'order'],
              'pattern_edited': ['pattern_ids'],
            }.entries) {
              if (value[group.key] != true) continue;
              if (existing[group.key] == true &&
                  group.value.any(
                    (field) =>
                        jsonEncode(existing[field]) != jsonEncode(value[field]),
                  )) {
                throw const FormatException(
                  'The backup conflicts with an edited sheet entry.',
                );
              }
              for (final field in group.value) {
                merged[field] = value[field];
              }
              merged[group.key] = true;
            }
            if (jsonEncode(existing) != jsonEncode(merged))
              changes.add(row(bucket, item.key, merged));
          } else {
            throw FormatException(
              'The backup conflicts with an existing $bucket record.',
            );
          }
        }
        if (existing == null) changes.add(row(bucket, item.key, value));
      }
    }
    await commit(changes);
  });

  String exportMarkdown() {
    final output = StringBuffer('# Pattern Studio practice\n');
    final practiced = entries(
      'attempts',
    ).map((attempt) => attempt['subpattern_id']).toSet();
    final attempted = entries(
      'attempts',
    ).map((attempt) => attempt['problem_id']).toSet();
    for (final node in subpatterns.where(
      (node) => practiced.contains(node['id']),
    )) {
      final attempts = entries(
        'attempts',
      ).where((attempt) => attempt['subpattern_id'] == node['id']);
      output.writeln('\n## ${node['name']}');
      for (final attempt in attempts) {
        final problem = get('problems', attempt['problem_id'] as String)!;
        final code = attempt['code'] as String? ?? '';
        final longestFence = RegExp(r'`+')
            .allMatches(code)
            .fold(2, (length, match) => max(length, match[0]!.length));
        final fence = '`' * (longestFence + 1);
        output.writeln(
          '\n### ${problem['title']}\n\n${problem['statement'] ?? ''}',
        );
        output.writeln(
          '\n${attempt['created_at']} · ${attempt['result']} · recognition ${attempt['recognition_seconds'] ?? 'unknown'} seconds',
        );
        output.writeln('\n$fence${attempt['language'] ?? ''}\n$code\n$fence');
        output.writeln('\n${attempt['notes'] ?? ''}');
        for (final mistake in attempt['mistakes'] as List? ?? []) {
          output.writeln('- ${mistake['category']} · ${mistake['text']}');
        }
      }
    }
    final unattempted = entries('problems').where(
      (problem) =>
          !attempted.contains(problem['id']) &&
          problem['catalogue_only'] != true,
    );
    if (unattempted.isNotEmpty) {
      output.writeln('\n## Practice bank');
      for (final problem in unattempted) {
        output.writeln(
          '\n### ${problem['title']}\n\n${problem['statement'] ?? ''}',
        );
      }
    }
    for (final sheet in entries('sheets')) {
      output.writeln('\n## ${sheet['name']}');
      for (final item in entries(
        'sheet_items',
      ).where((i) => i['sheet_id'] == sheet['id'])) {
        final problem = get('problems', item['problem_id'] as String)!;
        final url = sheetUrl(problem['url']);
        final label = problem['title'] as String;
        output.writeln(
          '- ${item['section']} · ${url == null ? label : '[$label]($url)'}',
        );
      }
    }
    final cards = entries('daily_cards');
    if (cards.isNotEmpty) output.writeln('\n## Daily practice');
    for (final card in cards) {
      output.writeln('\n### ${card['id']} · Goal ${card['goal']}');
      for (final slot in ['A', 'B', 'C']) {
        final item = (card['items'] as Record)[slot] as Record;
        final id = item['problem_id'] as String?;
        final node = item['node_id'] as String?;
        final title = id == null
            ? node == null
                  ? null
                  : ((get('taxonomy', node) ??
                        get('custom_nodes', node))?['name'])
            : (get('problems', id)?['title']);
        output.writeln('- $slot · ${title ?? item['reason']}');
      }
    }
    for (final drill in entries(
      'recognition_drills',
    ).where((d) => d['picked'] != null)) {
      output.writeln(
        '- Recognition drill · ${drill['day']} · ${drill['node_id']} · '
        '${drill['correct'] == true ? 'correct' : 'incorrect'} · ${drill['seconds']} seconds',
      );
    }
    for (final attempt in entries(
      'attempts',
    ).where((a) => a['surprise_id'] != null)) {
      output.writeln(
        '- Surprise · ${attempt['daily_day']} · '
        '${attempt['guessed_node_id'] ?? 'no guess'} · ${attempt['result']}',
      );
    }
    return output.toString();
  }
}
