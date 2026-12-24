import 'dart:convert';
import 'dart:math';

import 'coverage_wire.dart';
import 'paste.dart';
import 'practice_selection.dart';
import 'sheet_data.dart';
import 'store.dart';

export 'coverage_wire.dart' show reviewedSuggestion;

class Coverage {
  Coverage(this.store, {DateTime Function()? clock})
    : clock = clock ?? DateTime.now;
  final Store store;
  final DateTime Function() clock;

  Record get recognition => store.seed['recognition'] as Record? ?? {};
  Record? get report => store.get('coverage_cache', 'latest');
  List<Record> get decisions =>
      store.entries('coverage_decisions').toList()
        ..sort((a, b) => (a['id'] as String).compareTo(b['id'] as String));
  Map<String, Record> get _decisions => {
    for (final item in decisions) item['id'] as String: item,
  };
  List<Record> get _gaps => {
    for (final row in (recognition['unmapped'] as List? ?? []).cast<Record>())
      coverageKey(row['source'], row['label']): row,
    for (final row in (report?['inbox'] as List? ?? []).cast<Record>())
      coverageKey(row['source'], row['label']): row,
    for (final row in store.entries('pasted_labels'))
      coverageKey(row['source'], row['label']): row,
  }.values.toList();
  List<Record> get inbox {
    final resolutions = _decisions;
    return [
      for (final item in _gaps)
        if (!resolutions.containsKey(
          coverageKey(item['source'], item['label']),
        ))
          item,
    ];
  }

  List<Record> get sources {
    final reference = (store.seed['leetcode_reference_tags'] as List? ?? [])
        .toSet();
    final mappings = (recognition['mappings'] as List? ?? [])
        .cast<Record>()
        .where(
          (m) => m['source'] == 'leetcode' && (m['nodes'] as List).isNotEmpty,
        )
        .map((m) => m['label'])
        .toSet();
    final mapped = reference.intersection(mappings).length;
    final cached = {
      for (final row in (report?['sources'] as List? ?? []).cast<Record>())
        row['id']: row,
    };
    final local = _decisions;
    final gaps = (report?['inbox'] as List? ?? [])
        .cast<Record>()
        .where((row) => row['observed'] != false)
        .toList();
    return [
      {
        'id': 'leetcode',
        'status': 'static',
        'tags': reference.length,
        'mapped': mapped,
        'unmapped': reference.length - mapped,
        'ignored': 0,
      },
      for (final id in coverageSourceIds.where((id) => id != 'leetcode'))
        _status(cached[id] ?? {'id': id, 'status': 'unavailable'}, local, gaps),
    ];
  }

  Record _status(Record row, Map<String, Record> local, List<Record> gaps) {
    final date = recordTime(row, 'fetched_at');
    final stale =
        row['status'] == 'fresh' &&
        (report?['refresh_failed'] == true ||
            date == null ||
            clock().difference(date) >= const Duration(days: 1));
    final adjusted = {
      ...row,
      if (store.preferences[row['id']] == false)
        'status': 'disabled'
      else if (stale)
        'status': 'stale',
    };
    final count = row['unmapped'];
    if (count is! int) return adjusted;
    var mapped = 0;
    var ignored = 0;
    for (final gap in gaps.where(
      (g) => g['source'] == row['id'] && g['status'] == 'open',
    )) {
      final resolution = local[coverageKey(gap['source'], gap['label'])];
      if (resolution?['status'] == 'mapped') mapped++;
      if (resolution?['status'] == 'ignored') ignored++;
    }
    return {
      ...adjusted,
      'mapped': (row['mapped'] as int? ?? 0) + mapped,
      'ignored': (row['ignored'] as int? ?? 0) + ignored,
      'unmapped': max(0, count - mapped - ignored),
    };
  }

  Future<void> saveReport(Record data) => store.write(() async {
    if (!validCoverageReport(data)) {
      throw const FormatException(
        'The backend returned an invalid coverage report.',
      );
    }
    await store.commit([
      store.row('coverage_cache', 'latest', {
        ...data,
        'id': 'latest',
        'refresh_failed': false,
      }),
    ]);
  });

  Future<void> markRefreshFailed() => store.write(() async {
    if (report case final cached?) {
      await store.commit([
        store.row('coverage_cache', 'latest', {
          ...cached,
          'refresh_failed': true,
        }),
      ]);
    }
  });

  Future<void> resolve(
    Record item, {
    String? node,
    String? reason,
  }) => store.write(() async {
    final id = coverageKey(item['source'], item['label']);
    final decision = {
      'id': id,
      'source': item['source'],
      'label': item['label'],
      'status': node != null ? 'mapped' : 'ignored',
      if (node != null) 'node_id': node,
      if (reason != null) 'reason': reason.trim(),
    };
    if (!validCoverageDecision(decision, store.validSubpattern)) {
      throw const FormatException(
        'Choose a valid sub-pattern or enter a reason to ignore this label.',
      );
    }
    await store.commit([store.row('coverage_decisions', id, decision)]);
  });

  Future<void> reopen(String id) => store.write(
    () => store.commit([store.row('coverage_decisions', id, null)]),
  );

  Future<int> addToSheet(Record metadata) {
    final source = metadata['source'];
    final id = metadata['source_id'];
    final url = sheetUrl(metadata['url']);
    final title = nonEmpty(metadata['title']);
    if (title == null ||
        id is! String ||
        !RegExp(r'^[\w-]{1,100}$').hasMatch(id) ||
        url == null ||
        !(source == 'codeforces' && url.host == 'codeforces.com' ||
            source == 'atcoder' && url.host == 'atcoder.jp')) {
      throw const FormatException('Invalid external problem reference.');
    }
    final labels = (metadata['tags'] as List? ?? [])
        .whereType<String>()
        .toList();
    final resolutions = _decisions;
    return store.importSheetFile(
      jsonEncode({
        'name': source == 'codeforces' ? 'Codeforces' : 'AtCoder',
        'items': [
          {
            'title': title,
            'section': 'Saved problems',
            'source': source,
            'source_id': id,
            'url': url.toString(),
            if (metadata['rating'] case final int rating
                when source == 'codeforces')
              'rating': rating,
            'tags': labels,
            'pattern_ids': {
              for (final label in labels)
                if (resolutions[coverageKey(source, label)]?['node_id']
                    case final String node)
                  node,
            }.toList(),
          },
        ],
      }),
    );
  }
}
