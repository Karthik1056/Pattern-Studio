typedef Record = Map<String, dynamic>;

class PasteDraft {
  const PasteDraft(this.raw, this.fields, this.warnings);

  final String raw;
  final Map<String, String> fields;
  final List<String> warnings;

  String get title => fields['TITLE'] ?? '';
  String get statement => fields['DESCRIPTION'] ?? '';
  String get code => fields['CODE'] ?? '';
  String? get language => fields['LANGUAGE'];
  int? get recognitionSeconds => duration(fields['RECOGNITION']);
  int? get solveSeconds => duration(fields['TIME']);
}

final _field = RegExp(r'^([A-Za-z][A-Za-z0-9_ ]*):\s*(.*)$');
final _section = RegExp(
  r'^(DESCRIPTION|CODE|NOTES):\s*$',
  caseSensitive: false,
);
final _fence = RegExp(r'^\s*```([\w+#-]*)\s*$');
final _delimiter = RegExp(
  r'^\s*(?:=====|### Problem \d+)\s*$',
  caseSensitive: false,
);

PasteDraft parsePaste(String raw) {
  final lines = raw.split(RegExp(r'\r?\n'));
  final fields = <String, String>{};
  final sections = <String, List<String>>{};
  final warnings = <String>[];
  final first = lines.indexWhere((line) => line.trim().isNotEmpty);
  if (first < 0) return PasteDraft(raw, fields, warnings);
  if (_field.hasMatch(lines[first])) {
    String? section;
    var fenced = false;
    for (final line in lines.skip(first)) {
      final heading = _section.firstMatch(line);
      if (heading != null && !fenced) {
        section = heading[1]!.toUpperCase();
        sections.putIfAbsent(section, () => []);
      } else if (section != null) {
        sections[section]!.add(line);
        if (_fence.hasMatch(line)) fenced = !fenced;
      } else if (_field.firstMatch(line) case final match?) {
        fields[match[1]!.trim().toUpperCase()] = match[2]!.trim();
      }
    }
  } else {
    fields['TITLE'] = lines[first].replaceFirst(RegExp(r'^#+\s*'), '').trim();
    final rest = lines.skip(first + 1).toList();
    final start = rest.indexWhere((line) => _fence.hasMatch(line));
    if (start < 0) {
      final codeStart = rest.indexWhere(
        (line) => RegExp(
          r'^\s*(?:#include\b|def\s+\w+\(|function\s+\w+\(|public\s+class\s+)',
        ).hasMatch(line),
      );
      sections['DESCRIPTION'] = codeStart < 0
          ? rest
          : rest.take(codeStart).toList();
      if (codeStart >= 0) sections['CODE'] = rest.skip(codeStart).toList();
    } else {
      sections['DESCRIPTION'] = rest.take(start).toList();
      final end = rest.indexWhere((line) => _fence.hasMatch(line), start + 1);
      sections['CODE'] = end < 0
          ? rest.sublist(start)
          : rest.sublist(start, end + 1);
      if (end >= 0) sections['NOTES'] = rest.sublist(end + 1);
    }
  }
  for (final entry in sections.entries) {
    fields[entry.key] = entry.value.join('\n').trim();
  }
  final code = (fields['CODE'] ?? '').split('\n');
  final opening = _fence.firstMatch(code.first);
  if (opening != null) {
    if (opening[1]!.isNotEmpty) fields['LANGUAGE'] = opening[1]!;
    if (code.length > 1 && _fence.hasMatch(code.last)) {
      fields['CODE'] = code.skip(1).take(code.length - 2).join('\n');
    } else {
      fields['CODE'] = code.skip(1).join('\n');
      warnings.add('The code fence is missing its closing line.');
    }
  }
  final language =
      fields['LANGUAGE']?.toLowerCase() ?? inferLanguage(fields['CODE'] ?? '');
  if (language != null) {
    fields['LANGUAGE'] = switch (language) {
      'c++' || 'cxx' => 'cpp',
      'py' => 'python',
      'js' => 'javascript',
      _ => language,
    };
  }
  return PasteDraft(raw, fields, warnings);
}

String? inferLanguage(String code) {
  if (RegExp(r'^\s*#include\b', multiLine: true).hasMatch(code)) return 'cpp';
  if (RegExp(r'^\s*def\s+\w+\(', multiLine: true).hasMatch(code))
    return 'python';
  if (RegExp(r'\bpublic\s+(?:static|class)\b').hasMatch(code)) return 'java';
  if (RegExp(r'\bfunction\b|=>').hasMatch(code)) return 'javascript';
  return null;
}

int? duration(String? value) {
  final input = (value ?? '').trim().toLowerCase();
  if (input.isEmpty) return null;
  if (RegExp(r'^\d+$').hasMatch(input)) {
    final minutes = int.tryParse(input);
    return minutes != null && minutes <= 1000000 ? minutes * 60 : null;
  }
  final match = RegExp(
    r'^(?:(\d+)h)?\s*(?:(\d+)m)?\s*(?:(\d+)s)?$',
  ).firstMatch(input);
  if (match == null) return null;
  var result = 0;
  for (var i = 1; i <= 3; i++) {
    final number = int.tryParse(match[i] ?? '0');
    if (number == null || number > 1000000) return null;
    result += number * [3600, 60, 1][i - 1];
  }
  return result;
}

List<String> splitBulk(String raw) {
  final blocks = <String>[];
  var start = 0;
  var fenced = false;
  for (final match in RegExp(r'[^\n]*\n|[^\n]+$').allMatches(raw)) {
    final line = match[0]!.trimRight();
    if (!fenced && _delimiter.hasMatch(line)) {
      final block = raw.substring(start, match.start);
      if (block.trim().isNotEmpty) blocks.add(block);
      start = match.end;
    } else if (_fence.hasMatch(line)) {
      fenced = !fenced;
    }
  }
  final last = raw.substring(start);
  if (last.trim().isNotEmpty) blocks.add(last);
  return blocks;
}

String normalize(String text) =>
    text.toLowerCase().replaceAll(RegExp('[^a-z0-9]'), '');

bool oneEditApart(String a, String b) {
  if ((a.length - b.length).abs() > 1) return false;
  final short = a.length <= b.length ? a : b;
  final long = a.length <= b.length ? b : a;
  var offset = 0;
  var mistakes = 0;
  for (var i = 0; i < short.length; i++) {
    if (short[i] == long[i + offset]) continue;
    if (++mistakes > 1) return false;
    if (short.length != long.length) {
      offset = 1;
      if (short[i] != long[i + offset]) return false;
    }
  }
  return true;
}

List<String> complexityHints(String code) {
  return [
    if (RegExp(r'\b(sort|sorted)\s*\(').hasMatch(code))
      'Sorting often costs O(n log n). Check the cost of the surrounding work.',
    if (RegExp(r'\b(heapq|priority_queue)\b').hasMatch(code))
      'Heap insertion and removal generally cost O(log n) per operation.',
    if (RegExp(r'\b(unordered_map|unordered_set)\b').hasMatch(code))
      'Check how many distinct keys your hash table stores.',
  ];
}
