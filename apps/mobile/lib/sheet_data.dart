import 'dart:convert';

import 'paste.dart';

String? nonEmpty(Object? value) {
  if (value == null) return null;
  final text = value.toString().trim();
  return text.isEmpty ? null : text;
}

Uri? sheetUrl(Object? value) {
  final uri = Uri.tryParse(nonEmpty(value) ?? '');
  return uri != null &&
          uri.scheme == 'https' &&
          uri.host.isNotEmpty &&
          uri.userInfo.isEmpty
      ? uri
      : null;
}

String? platformId(Object? source, Object? id) {
  final platform = switch (nonEmpty(source)?.toLowerCase()) {
    'lc' => 'leetcode',
    'cf' => 'codeforces',
    final value => value,
  };
  final supplied = nonEmpty(id)?.toLowerCase();
  if (platform == null || supplied == null) return null;
  var number = supplied;
  final prefixes = [
    '$platform:',
    if (platform == 'leetcode') 'lc:',
    if (platform == 'codeforces') 'cf:',
  ];
  for (final prefix in prefixes) {
    if (number.startsWith(prefix)) {
      number = number.substring(prefix.length).trim();
      break;
    }
  }
  if ({'leetcode', 'cses'}.contains(platform) &&
      RegExp(r'^\d+$').hasMatch(number)) {
    number = number.replaceFirst(RegExp(r'^0+(?=\d)'), '');
  }
  return number.isEmpty ? null : '$platform:$number';
}

Set<String> problemKeys(Record row) {
  final keys = <String>{};
  final identity = platformId(row['source'], row['source_id']);
  if (identity != null) keys.add('source:$identity');
  final uri = sheetUrl(row['url']);
  if (uri != null) {
    final host = uri.host.replaceFirst(RegExp(r'^www\.'), '');
    final path = uri.path.replaceFirst(RegExp(r'/+$'), '');
    if (host == 'cses.fi' || host == 'new.cses.fi') {
      final task = RegExp(r'^/problemset/task/(\d+)$').firstMatch(path);
      if (task != null) keys.add('source:cses:${task[1]}');
    }
    keys.add('url:$host${uri.hasPort ? ':${uri.port}' : ''}$path');
  }
  return keys;
}

class SheetInput {
  const SheetInput(this.name, this.items, {this.metadata = const {}});

  final String name;
  final List<Record> items;
  final Record metadata;
}

List<String> patternIds(Object? value) => switch (value) {
  List values => values.map(nonEmpty).whereType<String>().toList(),
  String text =>
    text.split(RegExp(r'[,;|\s]+')).map(nonEmpty).whereType<String>().toList(),
  _ => [],
};

List<SheetInput> parseSheets(String raw, {String? fallbackName}) {
  final text = raw.replaceFirst('\uFEFF', '').trim();
  if (text.isEmpty) throw const FormatException('The sheet file is empty.');
  final metadata = <String, dynamic>{};
  List<Object?> rows;
  if (text.startsWith('[') || text.startsWith('{')) {
    final decoded = jsonDecode(text);
    if (decoded is List) {
      rows = decoded;
    } else if (decoded is Record && decoded['items'] is List) {
      rows = decoded['items'] as List;
      fallbackName =
          nonEmpty(decoded['sheet'] ?? decoded['name']) ?? fallbackName;
      for (final key in [
        'version',
        'retrieved_on',
        'retrieved_from',
        'sections',
      ]) {
        if (decoded[key] != null) metadata[key] = decoded[key];
      }
    } else {
      throw const FormatException(
        'Expected JSON rows or an object with items.',
      );
    }
  } else {
    final prefix = RegExp(
      r'^(?:[ \t]*#[^\r\n]*(?:\r\n|\n|\r|$))+',
    ).firstMatch(text);
    if (prefix != null) {
      for (final line in prefix[0]!.split(RegExp(r'[\r\n]+'))) {
        final match = RegExp(
          r'^\s*#\s*(version|retrieved_on|retrieved_from)\s*[:=]\s*(.+)$',
        ).firstMatch(line);
        if (match != null) metadata[match[1]!] = match[2]!.trim();
      }
    }
    final csv = _readCsv(text.substring(prefix?.end ?? 0));
    if (csv.isEmpty) throw const FormatException('The sheet has no rows.');
    final headers = csv.first.map((s) => s.trim().toLowerCase()).toList();
    if (headers.toSet().length != headers.length ||
        !headers.contains('title')) {
      throw const FormatException(
        'CSV needs a title column and unique headers.',
      );
    }
    rows = [
      for (final row in csv.skip(1))
        if (row.length == headers.length)
          Map<String, dynamic>.fromIterables(headers, row)
        else
          throw const FormatException('A CSV row does not match the header.'),
    ];
  }
  if (rows.isEmpty) throw const FormatException('The sheet has no problems.');

  final groups = <String, List<Record>>{};
  for (final (index, value) in rows.indexed) {
    if (value is! Record) throw FormatException('Invalid row ${index + 1}.');
    final title = nonEmpty(value['title']);
    if (title == null) throw FormatException('Row ${index + 1} needs a title.');
    final name = nonEmpty(value['sheet']) ?? fallbackName ?? 'Imported sheet';
    final url = nonEmpty(value['url']);
    if (url != null && sheetUrl(url) == null) {
      throw FormatException('Use an HTTPS problem URL in row ${index + 1}.');
    }
    final requestedOrder = nonEmpty(value['order']);
    final order = requestedOrder == null
        ? index + 1
        : int.tryParse(requestedOrder);
    if (order == null || order < 0) {
      throw FormatException('Use a non-negative order in row ${index + 1}.');
    }
    groups.putIfAbsent(name, () => []).add({
      'section': nonEmpty(value['section']) ?? 'General',
      'subsection': nonEmpty(value['subsection']),
      'order': order,
      'title': title,
      'source': nonEmpty(value['source'])?.toLowerCase() ?? 'other',
      'source_id': nonEmpty(value['source_id']),
      'url': url,
      'difficulty': nonEmpty(value['difficulty']),
      if (nonEmpty(value['statement'] ?? value['description'])
          case final statement?)
        'statement': statement,
      if (value['rating'] case final int rating when rating > 0)
        'rating': rating,
      'tags': patternIds(value['tags']),
      'pattern_ids': patternIds(value['pattern_ids']),
    });
  }
  return [
    for (final group in groups.entries)
      SheetInput(group.key, group.value, metadata: metadata),
  ];
}

List<List<String>> _readCsv(String text) {
  final rows = <List<String>>[];
  var row = <String>[];
  var field = StringBuffer();
  var quoted = false;
  var closed = false;
  void endField() {
    row.add(field.toString());
    field = StringBuffer();
    closed = false;
  }

  void endRow() {
    endField();
    if (row.any((cell) => cell.trim().isNotEmpty)) rows.add(row);
    row = [];
  }

  for (var i = 0; i < text.length; i++) {
    final char = text[i];
    if (quoted) {
      if (char != '"') {
        field.write(char);
      } else if (i + 1 < text.length && text[i + 1] == '"') {
        field.write('"');
        i++;
      } else {
        quoted = false;
        closed = true;
      }
    } else if (char == ',') {
      endField();
    } else if (char == '\r' || char == '\n') {
      if (char == '\r' && i + 1 < text.length && text[i + 1] == '\n') i++;
      endRow();
    } else if (char == '"' && field.isEmpty && !closed) {
      quoted = true;
    } else if (char == '"' || closed) {
      throw const FormatException('Invalid quoting in CSV.');
    } else {
      field.write(char);
    }
  }
  if (quoted) throw const FormatException('An opening CSV quote is unclosed.');
  endRow();
  return rows;
}
