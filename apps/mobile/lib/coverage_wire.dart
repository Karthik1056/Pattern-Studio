import 'paste.dart';
import 'practice_selection.dart';
import 'sheet_data.dart';

const coverageStatuses = {
  'static',
  'disabled',
  'unavailable',
  'fresh',
  'stale',
};
const coverageSourceIds = {
  'leetcode',
  'codeforces',
  'atcoder',
  'cses',
  'cp_algorithms',
  'neetcode',
  'striver',
  'interview',
};
String coverageKey(Object? source, Object? label) =>
    '$source:${nonEmpty(label)?.toLowerCase()}';

bool validCoverageDecision(Record value, bool Function(String) validNode) {
  final source = value['source'];
  final label = value['label'];
  final node = value['node_id'];
  return (coverageSourceIds.contains(source) || source == 'paste') &&
      label is String &&
      label.trim().isNotEmpty &&
      label.length <= 180 &&
      value['id'] == coverageKey(source, label) &&
      (value['status'] == 'mapped'
          ? node is String && validNode(node)
          : value['status'] == 'ignored' && nonEmpty(value['reason']) != null);
}

bool validCoverageReport(Record report) {
  final sources = report['sources'];
  final inbox = report['inbox'];
  return report['version'] == 1 &&
      recordTime(report, 'audited_at') != null &&
      sources is List &&
      sources.length <= coverageSourceIds.length &&
      sources.every(
        (row) =>
            row is Record &&
            coverageSourceIds.contains(row['id']) &&
            coverageStatuses.contains(row['status']) &&
            (row['fetched_at'] == null ||
                recordTime(row, 'fetched_at') != null) &&
            ['problems', 'tags', 'mapped', 'ignored', 'unmapped'].every(
              (key) =>
                  row[key] == null || row[key] is int && (row[key] as int) >= 0,
            ),
      ) &&
      inbox is List &&
      inbox.length <= 5000 &&
      inbox.every(
        (row) =>
            row is Record &&
            coverageSourceIds.contains(row['source']) &&
            row['label'] is String &&
            nonEmpty(row['label']) != null &&
            row['examples'] is List &&
            (row['examples'] as List).length <= 5 &&
            (row['examples'] as List).every(
              (item) =>
                  item is Record &&
                  item['title'] is String &&
                  sheetUrl(item['url']) != null,
            ),
      );
}

Record reviewedSuggestion(Record value, bool Function(String) validNode) {
  final primary = value['primary_subpattern'];
  final secondary = value['secondary_subpatterns'];
  final confidence = value['confidence'];
  final hash = value['response_hash'];
  if (!(primary == null || primary is String && validNode(primary)) ||
      secondary is! List ||
      secondary.length > 2 ||
      primary == null && secondary.isNotEmpty ||
      secondary.toSet().length != secondary.length ||
      !secondary.every(
        (id) => id is String && id != primary && validNode(id),
      ) ||
      confidence is! num ||
      !confidence.isFinite ||
      confidence < 0 ||
      confidence > 1 ||
      hash is! String ||
      !RegExp(r'^[a-f0-9]{64}$').hasMatch(hash)) {
    throw const FormatException(
      'The backend returned an invalid label suggestion.',
    );
  }
  return value;
}
