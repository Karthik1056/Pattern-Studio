import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'daily.dart';
import 'logger.dart';
import 'paste.dart';
import 'proxy.dart';
import 'sheet_data.dart';
import 'store.dart';

export 'proxy.dart' show GenerationConfig;

void notice(BuildContext context, String message) => ScaffoldMessenger.of(
  context,
).showSnackBar(SnackBar(content: Text(message)));

Future<String?> askForText(
  BuildContext context,
  String title,
  String label,
  String initial, {
  bool preserveWhitespace = false,
}) async {
  var value = initial;
  return showDialog<String>(
    context: context,
    builder: (dialog) => AlertDialog(
      title: Text(title),
      content: TextFormField(
        initialValue: initial,
        onChanged: (text) => value = text,
        maxLines: 8,
        minLines: 1,
        decoration: InputDecoration(labelText: label),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(dialog),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () =>
              Navigator.pop(dialog, preserveWhitespace ? value : value.trim()),
          child: const Text('Save'),
        ),
      ],
    ),
  );
}

Future<void> configureGeneration(
  BuildContext context,
  GenerationConfig config,
) async {
  try {
    await config.load();
    if (!context.mounted) return;
    final endpoint = await askForText(
      context,
      'Connection settings',
      'Backend URL',
      config.endpoint,
    );
    if (endpoint != null) await config.save(endpoint, '');
  } catch (error) {
    if (context.mounted) notice(context, error.toString());
  }
}

Future<List<Record>> generateBatch(
  GenerationConfig config,
  String id,
  String nodeId,
) async {
  final payload = await config.json(
    'POST',
    '/api/pattern-studio/generate',
    body: {'pattern_id': nodeId, 'difficulty': 'Mixed'},
  );
  final items = payload['items'];
  if (items is! List || items.length != 10) {
    throw const FormatException(
      'The backend must return exactly ten problems.',
    );
  }
  return [
    for (var i = 0; i < items.length; i++)
      {
        'slot_index': i + 1,
        'title': items[i]['title'],
        'statement': _generatedStatement(items[i] as Record),
      },
  ];
}

String _generatedStatement(Record problem) {
  final details = problem['details'] as Record;
  final body = StringBuffer(problem['statement']);
  body.write('\n\nConstraints\n${(details['constraints'] as List).join('\n')}');
  final examples = details['examples'] as List;
  for (var i = 0; i < examples.length; i++) {
    final example = examples[i] as Record;
    body.write(
      '\n\nExample ${i + 1}\nInput:\n${example['input']}\nOutput:\n${example['output']}\nExplanation:\n${example['explanation']}',
    );
  }
  return body.toString();
}

List<Record> decodeBatch(Record payload, {bool requireTen = false}) {
  final items = payload['problems'];
  if (items is! List ||
      items.isEmpty ||
      items.length > 10 ||
      requireTen && items.length != 10) {
    throw const FormatException('A batch needs one to ten problems.');
  }
  final slots = <int>{};
  final output = <Record>[];
  for (final item in items) {
    if (item is! Record ||
        item['slot_index'] is! int ||
        (item['slot_index'] as int) < 1 ||
        (item['slot_index'] as int) > 10 ||
        !slots.add(item['slot_index'] as int) ||
        item['title'] is! String ||
        (item['title'] as String).trim().isEmpty ||
        item['statement'] is! String ||
        (item['statement'] as String).trim().isEmpty) {
      throw const FormatException(
        'Each problem needs a unique slot, title, and statement.',
      );
    }
    final body = StringBuffer(item['statement']);
    for (final field in {
      'input': 'Input',
      'output': 'Output',
      'constraints': 'Constraints',
      'example': 'Example',
    }.entries) {
      final value = item[field.key];
      if (value is String && value.trim().isNotEmpty) {
        body.write('\n\n${field.value}\n$value');
      } else if (requireTen) {
        throw FormatException(
          'Slot ${item['slot_index']} is missing ${field.value}.',
        );
      }
    }
    output.add({
      'slot_index': item['slot_index'],
      'title': item['title'],
      'statement': body.toString(),
    });
  }
  return output..sort(
    (a, b) => (a['slot_index'] as int).compareTo(b['slot_index'] as int),
  );
}

class Studio extends StatefulWidget {
  const Studio({
    super.key,
    required this.store,
    required this.id,
    required this.config,
    this.practiceForProblem,
  });
  final Store store;
  final String id;
  final GenerationConfig config;
  final Future<PracticeLog?> Function(Record problem)? practiceForProblem;

  @override
  State<Studio> createState() => _StudioState();
}

class _StudioState extends State<Studio> {
  String requestId = newId();
  String copyBatchId = newId();
  String? activeBatch;
  bool busy = false;
  String? error;
  Store get store => widget.store;
  Record get node => store.nodes.firstWhere((node) => node['id'] == widget.id);
  Record get parent =>
      store.nodes.firstWhere((entry) => entry['id'] == node['parent_id']);

  Future<void> copyPrompt() async {
    final existingCount = store.generatedProblems(widget.id).length;
    final rendered = store.generationPrompt(widget.id, copyBatchId);
    if (RegExp(r'\{\{\w+\}\}').hasMatch(rendered)) {
      notice(
        context,
        'Fill the remaining fields in Prompt Studio before copying.',
      );
      return;
    }
    await Clipboard.setData(ClipboardData(text: rendered));
    if (mounted) {
      notice(
        context,
        existingCount > 0
            ? 'Follow-up (+5) prompt copied with $existingCount existing problems'
            : 'Practice prompt copied',
      );
    }
  }

  Future<void> generate() async {
    if (busy) return;
    if (store.isLocalNode(widget.id)) {
      notice(context, 'Use Copy prompt for a locally added sub-pattern.');
      return;
    }
    try {
      await widget.config.load();
    } catch (_) {
      // A missing or invalid saved token can be replaced in the dialog below.
    }
    if (!mounted) return;
    if (widget.config.endpoint.isEmpty) {
      await configureGeneration(context, widget.config);
      if (!mounted || widget.config.endpoint.isEmpty) return;
    }
    setState(() {
      busy = true;
      error = null;
    });
    try {
      final batch = await generateBatch(widget.config, requestId, widget.id);
      await store.importBatch(
        requestId,
        widget.id,
        batch,
        'hosted',
        jsonEncode(batch),
      );
      if (mounted)
        setState(() {
          activeBatch = requestId;
          requestId = newId();
        });
    } catch (failure) {
      if (mounted) setState(() => error = 'Could not generate. $failure');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> openImport() async {
    final id = await Navigator.push<String>(
      context,
      MaterialPageRoute(
        builder: (_) =>
            BatchImport(store: store, nodeId: widget.id, batchId: copyBatchId),
      ),
    );
    if (id != null && mounted)
      setState(() {
        activeBatch = id;
        copyBatchId = newId();
      });
  }

  @override
  Widget build(BuildContext context) {
    final batches =
        store
            .entries('batches')
            .where((batch) => batch['node_id'] == widget.id)
            .toList()
          ..sort(
            (a, b) => (b['created_at'] as String).compareTo(
              a['created_at'] as String,
            ),
          );
    final batch =
        activeBatch ?? (batches.isEmpty ? null : batches.first['id'] as String);
    final problems = <int, Record>{
      for (final problem
          in store
              .entries('problems')
              .where((p) => batch != null && p['batch_id'] == batch))
        problem['slot_index'] as int: problem,
    };
    final batchCounts = <String, int>{};
    for (final p in store.entries('problems')) {
      final batchId = p['batch_id'];
      if (batchId is String) {
        batchCounts[batchId] = (batchCounts[batchId] ?? 0) + 1;
      }
    }
    final existingCount = store.generatedProblems(widget.id).length;
    final slotIndices = problems.isEmpty
        ? [for (var i = 1; i <= levels.length; ++i) i]
        : (problems.keys.toList()..sort());
    final canonical = (node['canonical'] as List).cast<Record>().where(
      (entry) => entry['verified'] == true,
    );
    return Scaffold(
      appBar: AppBar(
        title: Text(parent['name'] as String),
        actions: [
          IconButton(
            icon: const Icon(Icons.edit_outlined),
            tooltip: 'Edit sub-pattern',
            onPressed: () async {
              await Navigator.push<void>(
                context,
                MaterialPageRoute(
                  builder: (_) => NodeEditor(store: store, node: node),
                ),
              );
              if (mounted) setState(() {});
            },
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(
            node['name'] as String,
            style: Theme.of(context).textTheme.headlineMedium,
          ),
          const SizedBox(height: 8),
          Text(
            '${(node['level_label'] as String? ?? 'core').toUpperCase()} · Tier ${node['tier']} · ${store.status(widget.id)}',
          ),
          if (node['summary'] case final String summary
              when summary.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(summary),
          ] else if (node['definition'] != node['name'])
            Text(node['definition'] as String),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              FilledButton.icon(
                onPressed: busy ? null : generate,
                icon: const Icon(Icons.auto_awesome),
                label: Text(busy ? 'Generating…' : 'Generate 10'),
              ),
              OutlinedButton.icon(
                onPressed: copyPrompt,
                icon: const Icon(Icons.copy),
                label: Text(
                  existingCount > 0 ? 'Copy prompt (+5)' : 'Copy prompt',
                ),
              ),
              OutlinedButton.icon(
                onPressed: openImport,
                icon: const Icon(Icons.content_paste),
                label: const Text('Paste problems'),
              ),
            ],
          ),
          if (busy) const LinearProgressIndicator(),
          if (error != null)
            Text(
              error!,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          const SizedBox(height: 8),
          ExpansionTile(
            title: const Text('Recognition and approach'),
            children: [
              for (final clue in {...node['signals'], ...parent['signals']})
                ListTile(title: Text(clue as String)),
              if (node['brute_force'] case final String brute)
                ListTile(
                  title: const Text('Brute force'),
                  subtitle: Text(brute),
                ),
              if (node['optimization'] case final String idea)
                ListTile(
                  title: const Text('Optimization'),
                  subtitle: Text(idea),
                ),
              for (final trap in node['traps'] as List)
                ListTile(
                  leading: const Icon(Icons.warning_amber),
                  title: Text(trap as String),
                ),
              for (final id in node['prerequisites'] as List)
                ListTile(
                  title: const Text('Prerequisite'),
                  subtitle: Text(
                    store.nodes.firstWhere((n) => n['id'] == id)['name']
                        as String,
                  ),
                ),
            ],
          ),
          if (batches.length > 1)
            DropdownButton<String>(
              value: batch,
              items: [
                for (var i = 0; i < batches.length; ++i)
                  (() {
                    final id = batches[i]['id'] as String;
                    final count = batchCounts[id] ?? 0;
                    return DropdownMenuItem(
                      value: id,
                      child: Text(
                        'Practice set ${batches.length - i} ($count ${count == 1 ? 'problem' : 'problems'})',
                      ),
                    );
                  })(),
              ],
              onChanged: (value) => setState(() => activeBatch = value),
            ),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Text(
              existingCount > 0
                  ? 'Practice ladder ($existingCount total)'
                  : 'Practice ladder',
              style: Theme.of(context).textTheme.titleLarge,
            ),
          ),
          for (final i in slotIndices)
            NeobrutalistBox(
              tone: problems[i] == null ? 'neutral' : 'teal',
              shadowOffset: 3,
              margin: const EdgeInsets.only(bottom: 10),
              padding: EdgeInsets.zero,
              child: ListTile(
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 2,
                ),
                leading: Container(
                  width: 36,
                  height: 36,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: brutalToneColors(
                      context,
                      problems[i] == null ? 'neutral' : 'teal',
                    ).$1,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    '$i',
                    style: TextStyle(
                      color: brutalToneColors(
                        context,
                        problems[i] == null ? 'neutral' : 'teal',
                      ).$2,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                title: Text(problems[i]?['title'] as String? ?? 'Empty slot'),
                subtitle: Text(
                  '${i >= 1 && i <= levels.length ? levels[i - 1] : 'Slot $i'} · ${slotStatus(problems[i])}',
                ),
                trailing: problems[i] == null
                    ? null
                    : const Icon(Icons.chevron_right),
                onTap: problems[i] == null
                    ? null
                    : () async {
                        final problem = problems[i]!;
                        final practice = await widget.practiceForProblem?.call(
                          problem,
                        );
                        if (!context.mounted) return;
                        await Navigator.push<void>(
                          context,
                          MaterialPageRoute(
                            builder: (_) => ProblemPage(
                              store: store,
                              problem: problem,
                              practice: practice,
                            ),
                          ),
                        );
                        if (mounted) setState(() {});
                      },
              ),
            ),
          ExpansionTile(
            title: const Text('Canonical practice'),
            children: [
              if (canonical.isEmpty)
                const ListTile(title: Text('No verified examples yet')),
              for (final item in canonical)
                ListTile(
                  title: Text(item['title'] as String),
                  subtitle: Text('${item['source']} · ${item['source_id']}'),
                  trailing: Icon(
                    item['source'] == 'original'
                        ? Icons.chevron_right
                        : Icons.open_in_new,
                  ),
                  onTap: () async {
                    final original = store.get(
                      'problems',
                      'original:${item['source_id']}',
                    );
                    if (item['source'] == 'original' && original != null) {
                      await Navigator.push<void>(
                        context,
                        MaterialPageRoute(
                          builder: (_) =>
                              ProblemPage(store: store, problem: original),
                        ),
                      );
                      if (mounted) setState(() {});
                    } else if (item['url'] != null) {
                      try {
                        await platform.invokeMethod<void>(
                          'openUrl',
                          item['url'],
                        );
                      } catch (failure) {
                        if (context.mounted) {
                          notice(context, 'Could not open link: $failure');
                        }
                      }
                    }
                  },
                ),
            ],
          ),
          ExpansionTile(
            title: const Text('Mistakes log'),
            children: [
              for (final attempt
                  in store
                      .entries('attempts')
                      .where((a) => a['subpattern_id'] == widget.id))
                for (final mistake in attempt['mistakes'] as List? ?? [])
                  ListTile(
                    title: Text(mistake['text'] as String),
                    subtitle: Text(mistake['category'] as String),
                  ),
            ],
          ),
          OutlinedButton(
            onPressed: () => Navigator.push<void>(
              context,
              MaterialPageRoute(
                builder: (_) => PromptPage(
                  store: store,
                  contextValues: {
                    'node_id': widget.id,
                    'subpattern': node['name'] as String,
                    'pattern': parent['name'] as String,
                    'my_pattern': node['name'] as String,
                    'list_of_subpatterns': node['name'] as String,
                    'batch': copyBatchId,
                  },
                ),
              ),
            ),
            child: const Text('Prompt Studio'),
          ),
        ],
      ),
    );
  }

  String slotStatus(Record? problem) {
    if (problem == null) return 'Empty';
    final attempts = store.history(problem['id'] as String);
    if (attempts.isEmpty) return 'Generated';
    return attempts.first['result'] == 'solved' ? 'Solved' : 'Needs revision';
  }
}

class BatchImport extends StatefulWidget {
  const BatchImport({
    super.key,
    required this.store,
    required this.nodeId,
    required this.batchId,
  });
  final Store store;
  final String nodeId;
  final String batchId;
  @override
  State<BatchImport> createState() => _BatchImportState();
}

class _BatchImportState extends State<BatchImport> {
  final text = TextEditingController();
  List<Record>? preview;
  String parsed = '';
  String? error;
  bool saving = false;

  @override
  void dispose() {
    text.dispose();
    super.dispose();
  }

  void review() {
    try {
      final raw = text.text.trim();
      final blocks = raw.startsWith('{') ? <String>[] : splitBulk(raw);
      if (!raw.startsWith('{') && (blocks.isEmpty || blocks.length > 10)) {
        throw const FormatException(
          'Paste one to ten problem blocks separated by =====.',
        );
      }
      final parsed = raw.startsWith('{')
          ? decodeBatch(jsonDecode(raw) as Record)
          : [
              for (var i = 0; i < blocks.length; i++)
                (() {
                  final item = parsePaste(blocks[i]);
                  if (item.title.isEmpty || item.statement.isEmpty) {
                    throw FormatException(
                      'Problem ${i + 1} needs a title and statement.',
                    );
                  }
                  return {
                    'slot_index': i + 1,
                    'title': item.title,
                    'statement': item.statement,
                  };
                })(),
            ];
      setState(() {
        preview = parsed;
        error = null;
        this.parsed = text.text;
      });
    } catch (failure) {
      setState(() {
        preview = null;
        error = '$failure';
      });
    }
  }

  Future<void> save() async {
    if (saving || preview == null || parsed != text.text) return;
    setState(() => saving = true);
    final duplicate = widget.store
        .entries('jobs')
        .where(
          (job) =>
              job['raw'] == parsed &&
              widget.store.get('batches', job['id'] as String)?['node_id'] ==
                  widget.nodeId,
        );
    final id = duplicate.isEmpty
        ? widget.batchId
        : duplicate.first['id'] as String;
    try {
      await widget.store.importBatch(
        id,
        widget.nodeId,
        preview!,
        'paste',
        parsed,
      );
      if (mounted) Navigator.pop(context, id);
    } catch (failure) {
      if (mounted)
        setState(() {
          saving = false;
          error = 'Import failed: $failure';
        });
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Paste practice set')),
    body: ListView(
      padding: const EdgeInsets.all(16),
      children: [
        TextField(
          controller: text,
          minLines: 8,
          maxLines: 18,
          onChanged: (_) => setState(() => preview = null),
          decoration: const InputDecoration(
            labelText: 'Paste the AI response',
            border: OutlineInputBorder(),
          ),
        ),
        const SizedBox(height: 12),
        OutlinedButton(
          onPressed: saving ? null : review,
          child: const Text('Preview import'),
        ),
        if (error != null)
          Text(
            error!,
            style: TextStyle(color: Theme.of(context).colorScheme.error),
          ),
        if (preview case final records?) ...[
          (() {
            final existingTitles = {
              for (final item in widget.store.generatedProblems(widget.nodeId))
                normalize(item['title'] as String? ?? ''),
            }..remove('');
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final record in records)
                  ListTile(
                    title: Text(record['title'] as String),
                    subtitle: Text(
                      existingTitles.contains(
                            normalize(record['title'] as String),
                          )
                          ? 'Slot ${record['slot_index']} · Possible repeat of an existing problem'
                          : 'Slot ${record['slot_index']}',
                    ),
                  ),
              ],
            );
          })(),
          FilledButton(
            onPressed: saving ? null : save,
            child: Text(
              'Import ${records.length} ${records.length == 1 ? 'problem' : 'problems'}',
            ),
          ),
        ],
      ],
    ),
  );
}

class ProblemPage extends StatefulWidget {
  const ProblemPage({
    super.key,
    required this.store,
    required this.problem,
    this.practice,
  });
  final Store store;
  final Record problem;
  final PracticeLog? practice;
  @override
  State<ProblemPage> createState() => _ProblemPageState();
}

class ProblemSection {
  const ProblemSection({
    required this.kind,
    required this.title,
    required this.body,
  });

  final String kind; // 'question' | 'constraints' | 'example'
  final String title;
  final String body;
}

String _normalizeProblemHeading(String line) {
  var value = line.trim();
  value = value.replaceFirst(RegExp(r'^#{1,6}\s+'), '');
  value = value.replaceAll('**', '').replaceAll('__', '').trim();
  if (value.endsWith(':')) {
    value = value.substring(0, value.length - 1).trim();
  }
  return value;
}

String _titleCaseHeading(String value) => value
    .split(RegExp(r'\s+'))
    .where((part) => part.isNotEmpty)
    .map(
      (part) => part.length == 1
          ? part.toUpperCase()
          : '${part[0].toUpperCase()}${part.substring(1).toLowerCase()}',
    )
    .join(' ');

List<ProblemSection> parseProblemSections(String raw) {
  final text = raw.trim();
  if (text.isEmpty) return const [];
  final lines = text.split(RegExp(r'\r?\n'));
  final sections = <ProblemSection>[];
  var kind = 'question';
  var title = 'Question';
  var buffer = <String>[];

  void flush() {
    if (kind == 'drop') {
      buffer = <String>[];
      return;
    }
    final body = buffer.join('\n').trim();
    if (body.isNotEmpty) {
      sections.add(ProblemSection(kind: kind, title: title, body: body));
    }
    buffer = <String>[];
  }

  final constraintsRe = RegExp(r'^constraints?$', caseSensitive: false);
  final exampleRe = RegExp(
    r'^(?:example|sample)(?:\s+\d+)?$',
    caseSensitive: false,
  );
  final examplesPluralRe = RegExp(r'^(?:examples|samples)$', caseSensitive: false);
  final hintRe = RegExp(r'^hints?$', caseSensitive: false);
  final hintInlineRe = RegExp(
    r'^(?:\*\*|__)?hints?(?:\*\*|__)?\s*:\s*.+$',
    caseSensitive: false,
  );
  final ioRe = RegExp(
    r'^(?:input|output)(?:\s+format)?$',
    caseSensitive: false,
  );

  for (final line in lines) {
    final normalized = _normalizeProblemHeading(line);
    final isShortHeading = normalized.isNotEmpty && normalized.length <= 32;
    if (isShortHeading && hintRe.hasMatch(normalized)) {
      flush();
      kind = 'drop';
      title = '';
      continue;
    }
    if (hintInlineRe.hasMatch(line.trim())) {
      continue;
    }
    if (isShortHeading && constraintsRe.hasMatch(normalized)) {
      flush();
      kind = 'constraints';
      title = 'Constraints';
      continue;
    }
    if (isShortHeading && examplesPluralRe.hasMatch(normalized)) {
      flush();
      kind = 'drop';
      title = '';
      continue;
    }
    if (isShortHeading && exampleRe.hasMatch(normalized)) {
      flush();
      kind = 'example';
      title = _titleCaseHeading(normalized);
      continue;
    }
    if (isShortHeading && kind != 'example' && ioRe.hasMatch(normalized)) {
      flush();
      kind = 'drop';
      title = '';
      continue;
    }
    buffer.add(line);
  }
  flush();
  return sections;
}

(Color, Color) brutalToneColors(BuildContext context, String tone) {
  final dark = Theme.of(context).colorScheme.brightness == Brightness.dark;
  return switch (tone) {
    'blue' => (
      dark ? const Color(0xFF1A2F4D) : const Color(0xFFCFE2FA),
      dark ? const Color(0xFFA7CCF8) : const Color(0xFF1D4B8F),
    ),
    'alert' => (
      dark ? const Color(0xFF421E1E) : const Color(0xFFFAD2D2),
      dark ? const Color(0xFFFCA5A5) : const Color(0xFF942626),
    ),
    'neutral' => (
      dark ? const Color(0xFF2B2823) : const Color(0xFFEFE7D3),
      dark ? const Color(0xFFF2ECE1) : const Color(0xFF2A2622),
    ),
    _ => (
      dark ? const Color(0xFF163830) : const Color(0xFFC9E8DC),
      dark ? const Color(0xFFA6E0CD) : const Color(0xFF0F5143),
    ),
  };
}

Color sketchBorderColor(BuildContext context) =>
    Theme.of(context).colorScheme.onSurface;

class SketchSurface extends StatelessWidget {
  const SketchSurface({
    super.key,
    required this.child,
    this.color,
    this.radius = 10,
    this.shadowOffset = 4,
    this.strokeWidth = 2,
    this.seed = 7,
    this.margin = EdgeInsets.zero,
  });

  final Widget child;
  final Color? color;
  final double radius;
  final double shadowOffset;
  final double strokeWidth;
  final int seed;
  final EdgeInsetsGeometry margin;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final fill = color ?? scheme.surfaceContainerLow;
    final borderInk = sketchBorderColor(context);
    return Container(
      margin: margin,
      decoration: BoxDecoration(
        color: fill,
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(color: borderInk, width: strokeWidth),
        boxShadow: shadowOffset <= 0
            ? null
            : [
                BoxShadow(
                  color: borderInk,
                  offset: Offset(shadowOffset, shadowOffset),
                  blurRadius: 0,
                ),
              ],
      ),
      child: child,
    );
  }
}

BoxDecoration brutalCardDecoration(
  BuildContext context, {
  Color? color,
  double radius = 10,
  double shadowOffset = 3,
  double borderWidth = 2,
}) {
  final scheme = Theme.of(context).colorScheme;
  final borderInk = sketchBorderColor(context);
  return BoxDecoration(
    color: color ?? scheme.surfaceContainerLow,
    borderRadius: BorderRadius.circular(radius),
    border: Border.all(color: borderInk, width: borderWidth),
    boxShadow: [
      BoxShadow(
        color: borderInk,
        offset: Offset(shadowOffset, shadowOffset),
        blurRadius: 0,
      ),
    ],
  );
}

class NeobrutalistBox extends StatelessWidget {
  const NeobrutalistBox({
    super.key,
    required this.child,
    this.badge,
    this.tone = 'teal',
    this.shadowOffset = 4,
    this.padding = const EdgeInsets.all(14),
    this.margin = const EdgeInsets.only(bottom: 14),
    this.onTap,
  });

  final Widget child;
  final String? badge;
  final String tone; // 'teal' | 'blue' | 'neutral' | 'alert'
  final double shadowOffset;
  final EdgeInsetsGeometry padding;
  final EdgeInsetsGeometry margin;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final borderInk = sketchBorderColor(context);
    final (badgeBg, badgeFg) = brutalToneColors(context, tone);
    final seed = (badge ?? tone).codeUnits.fold<int>(7, (a, b) => a + b);

    final content = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (badge != null) ...[
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 9),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: badgeBg,
                borderRadius: BorderRadius.circular(6),
                border: Border.all(color: borderInk, width: 1.5),
              ),
              child: Text(
                badge!,
                style: Theme.of(context).textTheme.labelLarge?.copyWith(
                  color: badgeFg,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
          Divider(height: 1.5, thickness: 1.5, color: borderInk),
        ],
        Padding(padding: padding, child: child),
      ],
    );

    return SketchSurface(
      margin: margin,
      shadowOffset: shadowOffset,
      seed: seed,
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(9),
        clipBehavior: Clip.antiAlias,
        child: onTap == null ? content : InkWell(onTap: onTap, child: content),
      ),
    );
  }
}

const _unicodeSuperscripts = <String, String>{
  '⁰': '0',
  '¹': '1',
  '²': '2',
  '³': '3',
  '⁴': '4',
  '⁵': '5',
  '⁶': '6',
  '⁷': '7',
  '⁸': '8',
  '⁹': '9',
  '⁺': '+',
  '⁻': '-',
  'ⁿ': 'n',
  'ⁱ': 'i',
};

String _normalizeConstraintPowers(String text) {
  final lines = text.split('\n');
  final comparisonRe = RegExp(r'<=|>=|<|>');
  final flatTenRe = RegExp(
    r'(?:^|(?<=<=|>=|<|>|=|\s))(-?)10(4|5|6|7|8|9|1[0-8])(?![0-9^])',
  );
  final flatTwoRe = RegExp(
    r'(?:^|(?<=<=|>=|<|>|=|\s))(-?)2(31|32|63)(?=\s*(?:[-+]|$|<=|>=|<|>|,|\)))',
  );
  return [
    for (final line in lines)
      if (comparisonRe.hasMatch(line) && !line.contains('^'))
        line
            .replaceAllMapped(flatTenRe, (m) => '${m[1]}10^${m[2]}')
            .replaceAllMapped(flatTwoRe, (m) => '${m[1]}2^${m[2]}')
      else
        line,
  ].join('\n');
}

String _normalizeUnicodeSuperscripts(String text) {
  final buf = StringBuffer();
  var i = 0;
  while (i < text.length) {
    final ch = text[i];
    if (_unicodeSuperscripts.containsKey(ch)) {
      final exp = StringBuffer();
      while (i < text.length && _unicodeSuperscripts.containsKey(text[i])) {
        exp.write(_unicodeSuperscripts[text[i]]!);
        i++;
      }
      buf.write('^$exp');
    } else {
      buf.write(ch);
      i++;
    }
  }
  return buf.toString();
}

String formatMathText(String text, {bool isConstraints = false}) {
  final withUnicode = _normalizeUnicodeSuperscripts(text);
  return isConstraints ? _normalizeConstraintPowers(withUnicode) : withUnicode;
}

List<InlineSpan> _buildMathSpans(
  String text,
  TextStyle? baseStyle, {
  bool isConstraints = false,
}) {
  final normalized = formatMathText(text, isConstraints: isConstraints);
  final powerRe = RegExp(r'([A-Za-z0-9)\]])\^(?:\{([^}]+)\}|([+-]?[A-Za-z0-9]+))');
  final spans = <InlineSpan>[];
  final baseSize = baseStyle?.fontSize ?? 15.5;
  final supStyle = baseStyle?.copyWith(
    fontSize: baseSize * 0.72,
    height: 1.0,
    fontFeatures: const [FontFeature.tabularFigures()],
  );
  var cursor = 0;
  for (final match in powerRe.allMatches(normalized)) {
    if (match.start > cursor) {
      spans.add(
        TextSpan(text: normalized.substring(cursor, match.start), style: baseStyle),
      );
    }
    spans.add(TextSpan(text: match[1]!, style: baseStyle));
    final exponent = match[2] ?? match[3]!;
    spans.add(
      WidgetSpan(
        alignment: PlaceholderAlignment.top,
        child: Transform.translate(
          offset: Offset(0, -baseSize * 0.12),
          child: Text(exponent, style: supStyle),
        ),
      ),
    );
    cursor = match.end;
  }
  if (cursor < normalized.length) {
    spans.add(TextSpan(text: normalized.substring(cursor), style: baseStyle));
  }
  return spans;
}

class _NeobrutalistSectionBox extends StatelessWidget {
  const _NeobrutalistSectionBox({required this.section});

  final ProblemSection section;

  @override
  Widget build(BuildContext context) {
    final ink = Theme.of(context).colorScheme.onSurface;
    final tone = switch (section.kind) {
      'constraints' => 'blue',
      'example' => 'neutral',
      _ => 'teal',
    };
    final baseStyle = Theme.of(
      context,
    ).textTheme.bodyMedium?.copyWith(height: 1.45, color: ink);
    return NeobrutalistBox(
      badge: section.title,
      tone: tone,
      child: section.kind == 'example'
          ? _buildExampleBody(context, section.body, ink)
          : SelectableText.rich(
              TextSpan(
                children: _buildMathSpans(
                  section.body,
                  baseStyle,
                  isConstraints: section.kind == 'constraints',
                ),
              ),
            ),
    );
  }

  Widget _buildExampleBody(BuildContext context, String body, Color ink) {
    final baseStyle = Theme.of(
      context,
    ).textTheme.bodyMedium?.copyWith(height: 1.45, color: ink);
    final labelRe = RegExp(
      r'^(Input|Output|Explanation):',
      caseSensitive: false,
    );
    final spans = <InlineSpan>[];
    final lines = body.split('\n');
    for (var i = 0; i < lines.length; i++) {
      final line = lines[i];
      final match = labelRe.firstMatch(line.trimLeft());
      if (match != null) {
        final leading = line.length - line.trimLeft().length;
        final labelEnd = leading + match.end;
        spans.add(
          TextSpan(
            text: line.substring(0, labelEnd),
            style: baseStyle?.copyWith(fontWeight: FontWeight.w700),
          ),
        );
        spans.addAll(
          _buildMathSpans(line.substring(labelEnd), baseStyle),
        );
      } else {
        spans.addAll(_buildMathSpans(line, baseStyle));
      }
      if (i < lines.length - 1) {
        spans.add(TextSpan(text: '\n', style: baseStyle));
      }
    }
    return SelectableText.rich(TextSpan(children: spans));
  }
}

class _ProblemPageState extends State<ProblemPage> {
  Record get problem => widget.problem;

  @override
  void initState() {
    super.initState();
    unawaited(
      widget.store
          .recordProblemExposure(problem['id'] as String)
          .catchError(
            (Object error) =>
                debugPrint('Could not save problem exposure: $error'),
          ),
    );
  }

  String template() =>
      'PROBLEM_ID: ${problem['id']}\nTITLE: ${problem['title']}\n'
      'RECOGNITION: \nTIME: \nRESULT: \nHINTS: 0\nCONFIDENCE: \nLANGUAGE: \nCODE:\n\nNOTES:\n';

  Future<void> logger([Record? edit]) async {
    await Navigator.push<void>(
      context,
      MaterialPageRoute(
        builder: (routeContext) => Scaffold(
          appBar: AppBar(
            title: Text(edit == null ? 'Log solution' : 'Edit attempt'),
          ),
          body: Logger(
            store: widget.store,
            problem: problem,
            initialText: edit == null
                ? template()
                : edit['raw_paste'] as String? ?? template(),
            edit: edit,
            practice: edit == null ? widget.practice : null,
            onSaved: () => Navigator.pop(routeContext),
          ),
        ),
      ),
    );
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final history = widget.store.history(problem['id'] as String);
    final nodeId =
        widget.practice?.suggested ??
        problem['target_subpattern_id'] as String?;
    final node = nodeId == null
        ? null
        : widget.store.nodes.firstWhere((entry) => entry['id'] == nodeId);
    final parent = node == null
        ? null
        : widget.store.nodes.firstWhere(
            (entry) => entry['id'] == node['parent_id'],
          );
    final saved =
        widget.store.get('problems', problem['id'] as String) ?? problem;
    final statement = saved['statement'] as String? ?? '';
    final sections = parseProblemSections(statement);
    final sourceUrl = sheetUrl(saved['url']);

    Future<void> editStatement({
      bool includeTitle = false,
      String? importedStatement,
    }) async {
      final problemId = saved['id'] as String;
      final title = includeTitle
          ? await askForText(
              context,
              'Edit problem title',
              'Title',
              saved['title'] as String,
            )
          : saved['title'] as String;
      if (title == null || !context.mounted) return;
      final body = await askForText(
        context,
        importedStatement != null
            ? 'Review imported statement'
            : statement.isEmpty
            ? 'Add problem statement'
            : 'Edit statement',
        'Statement',
        importedStatement ?? statement,
      );
      if (body == null || !context.mounted) return;
      try {
        if (widget.store.get('problems', problemId) == null) {
          await widget.store.commit([
            widget.store.row('problems', problemId, {
              ...saved,
              'title': title.trim(),
              'statement': body.trim(),
              'catalogue_only': false,
            }),
          ]);
        } else {
          await widget.store.editProblem(problemId, title, body);
        }
        if (mounted) setState(() {});
      } catch (failure) {
        if (context.mounted) {
          notice(context, 'Could not update problem: $failure');
        }
      }
    }

    Future<void> openSource() async {
      if (sourceUrl == null) return;
      try {
        final imported = await platform.invokeMethod<String>('openInApp', {
          'url': sourceUrl.toString(),
          'title': saved['title'] as String,
          'allowImport': statement.isEmpty,
        });
        if (imported != null && context.mounted) {
          await editStatement(importedStatement: imported);
        }
      } on MissingPluginException {
        try {
          await platform.invokeMethod<void>('openUrl', sourceUrl.toString());
        } catch (_) {
          if (context.mounted) {
            notice(context, 'Could not open the problem link.');
          }
        }
      } catch (_) {
        if (context.mounted) {
          notice(context, 'Could not open the problem link.');
        }
      }
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(saved['title'] as String),
        actions: [
          IconButton(
            tooltip: statement.isEmpty
                ? 'Add problem statement'
                : 'Edit problem',
            icon: const Icon(Icons.edit_outlined),
            onPressed: () => editStatement(includeTitle: true),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 20, 24),
        children: [
          if (sections.isEmpty) ...[
            _NeobrutalistSectionBox(
              section: ProblemSection(
                kind: 'question',
                title: 'Question',
                body: sourceUrl == null
                    ? 'No statement saved yet. Tap below to add it.'
                    : 'No statement saved yet. Open the official page right inside the app or paste your own copy below.',
              ),
            ),
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  if (sourceUrl != null)
                    FilledButton.icon(
                      onPressed: openSource,
                      icon: const Icon(Icons.article_outlined),
                      label: const Text('View problem in app'),
                    ),
                  OutlinedButton.icon(
                    onPressed: editStatement,
                    icon: const Icon(Icons.edit_note),
                    label: const Text('Add / Paste statement'),
                  ),
                ],
              ),
            ),
          ] else
            for (final section in sections)
              _NeobrutalistSectionBox(section: section),
          if (sourceUrl != null && sections.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  onPressed: openSource,
                  icon: const Icon(Icons.article_outlined),
                  label: const Text('View in app'),
                ),
              ),
            ),
          const SizedBox(height: 4),
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              onPressed: () => logger(),
              child: const Text('Log solution'),
            ),
          ),
          const SizedBox(height: 20),
          Text('Attempts', style: Theme.of(context).textTheme.titleLarge),
          if (history.isEmpty) const Text('No attempts yet'),
          for (final attempt in history)
            ExpansionTile(
              title: Text((attempt['result'] as String).replaceAll('_', ' ')),
              subtitle: Text(
                '${attempt['created_at']} · ${attempt['language'] ?? 'Language unspecified'}',
              ),
              children: [
                if ((attempt['code'] as String? ?? '').isNotEmpty)
                  SelectableText(attempt['code'] as String),
                if ((attempt['notes'] as String? ?? '').isNotEmpty)
                  ListTile(title: Text(attempt['notes'] as String)),
                for (final mistake in attempt['mistakes'] as List? ?? [])
                  ListTile(
                    title: Text(mistake['text'] as String),
                    subtitle: Text(mistake['category'] as String),
                  ),
                OutlinedButton(
                  onPressed: () => logger(attempt),
                  child: const Text('Edit attempt'),
                ),
              ],
            ),
        ],
      ),
    );
  }
}

class PromptPage extends StatefulWidget {
  const PromptPage({
    super.key,
    required this.store,
    required this.contextValues,
  });
  final Store store;
  final Map<String, String> contextValues;

  @override
  State<PromptPage> createState() => _PromptPageState();
}

class _PromptPageState extends State<PromptPage> {
  String selection = 'T1';
  bool detailed = false;
  bool includeExisting = true;
  final values = <String, String>{};
  final placeholders = RegExp(r'\{\{(\w+)\}\}');

  @override
  Widget build(BuildContext context) {
    final templates = widget.store.seed['prompts'] as Record;
    final text = widget.store.prompt(selection);
    final fields = placeholders.allMatches(text).map((m) => m[1]!).toSet();
    final contextValues = {...widget.contextValues, ...values};
    final missing = fields
        .where((name) => (contextValues[name] ?? '').trim().isEmpty)
        .toList();
    final rendered = text.replaceAllMapped(
      placeholders,
      (m) => contextValues[m[1]]?.trim().isNotEmpty == true
          ? contextValues[m[1]]!
          : m[0]!,
    );
    final targetNode = widget.store.subpatterns
        .where(
          (n) =>
              n['id'] == contextValues['node_id'] ||
              n['name'] == contextValues['subpattern'],
        )
        .firstOrNull;
    final existingCount = targetNode == null
        ? 0
        : widget.store.generatedProblems(targetNode['id'] as String).length;
    final scoped = selection == 'T1' && targetNode != null
        ? (existingCount > 0 && includeExisting
              ? widget.store.generationPrompt(
                  targetNode['id'] as String,
                  contextValues['batch'] ?? 'batch',
                  includeExisting: true,
                )
              : '$rendered\n\n${widget.store.generationBrief(targetNode['id'] as String)}')
        : rendered;
    final prompt = detailed
        ? '$scoped\n\nCheck assumptions, examples, and edge cases before responding.'
        : scoped;
    return Scaffold(
      appBar: AppBar(title: const Text('Prompt Studio')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          DropdownButton<String>(
            isExpanded: true,
            value: selection,
            items: templates.entries
                .map(
                  (entry) => DropdownMenuItem(
                    value: entry.key,
                    child: Text(entry.value['name'] as String),
                  ),
                )
                .toList(),
            onChanged: (value) =>
                setState(() => selection = value ?? selection),
          ),
          if (selection == 'T1' && existingCount > 0)
            SwitchListTile(
              title: Text('Follow-up (+5 excluding $existingCount saved)'),
              value: includeExisting,
              onChanged: (value) => setState(() => includeExisting = value),
            ),
          SwitchListTile(
            title: const Text('Detailed'),
            value: detailed,
            onChanged: (value) => setState(() => detailed = value),
          ),
          for (final name in fields.where(
            (name) => (widget.contextValues[name] ?? '').isEmpty,
          ))
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: TextFormField(
                key: ValueKey(name),
                initialValue: values[name],
                onChanged: (value) => setState(() => values[name] = value),
                decoration: InputDecoration(
                  labelText: name.replaceAll('_', ' '),
                  border: const OutlineInputBorder(),
                ),
              ),
            ),
          SelectableText(prompt),
          if (missing.isNotEmpty)
            Text('\nFill ${missing.join(', ').replaceAll('_', ' ')} to copy.'),
          const SizedBox(height: 12),
          FilledButton.icon(
            icon: const Icon(Icons.copy),
            label: const Text('Copy'),
            onPressed: missing.isNotEmpty
                ? null
                : () async {
                    await Clipboard.setData(ClipboardData(text: prompt));
                    if (context.mounted) notice(context, 'Prompt copied');
                  },
          ),
        ],
      ),
    );
  }
}

class NodeEditor extends StatefulWidget {
  const NodeEditor({super.key, required this.store, required this.node});
  final Store store;
  final Record node;

  @override
  State<NodeEditor> createState() => _NodeEditorState();
}

class _NodeEditorState extends State<NodeEditor> {
  final fields = <String, TextEditingController>{};
  String status = '';
  bool saving = false;

  @override
  void initState() {
    super.initState();
    for (final name in [
      'name',
      'definition',
      'brute_force',
      'optimization',
      'signals',
      'traps',
      'aliases',
    ]) {
      final value = widget.node[name];
      fields[name] = TextEditingController(
        text: value is List ? value.join('\n') : value as String?,
      );
    }
    status =
        widget.store.get('status', widget.node['id'] as String)?['value']
            as String? ??
        '';
  }

  @override
  void dispose() {
    for (final field in fields.values) {
      field.dispose();
    }
    super.dispose();
  }

  Future<void> save() async {
    if (fields['name']!.text.trim().isEmpty) {
      notice(context, 'Enter a pattern name.');
      return;
    }
    setState(() => saving = true);
    final store = widget.store;
    final id = widget.node['id'] as String;
    try {
      await store.commit([
        store.row('edits', id, {
          for (final entry in fields.entries)
            entry.key: ['signals', 'traps', 'aliases'].contains(entry.key)
                ? entry.value.text
                      .split('\n')
                      .map((line) => line.trim())
                      .where((line) => line.isNotEmpty)
                      .toList()
                : entry.value.text.trim(),
        }),
        store.row('status', id, status.isEmpty ? null : {'value': status}),
      ]);
      if (mounted) Navigator.pop(context);
    } catch (failure) {
      if (mounted) {
        setState(() => saving = false);
        notice(context, 'Save failed: $failure');
      }
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Edit taxonomy node')),
    body: ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text(widget.node['id'] as String),
        for (final entry in fields.entries)
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: TextField(
              controller: entry.value,
              minLines: 1,
              maxLines: 4,
              decoration: InputDecoration(
                labelText: entry.key.replaceAll('_', ' '),
                border: const OutlineInputBorder(),
              ),
            ),
          ),
        if (widget.node['kind'] == 'subpattern')
          DropdownButton<String>(
            value: status,
            items: const [
              DropdownMenuItem(value: '', child: Text('Automatic status')),
              DropdownMenuItem(
                value: 'Not started',
                child: Text('Not started'),
              ),
              DropdownMenuItem(value: 'Learning', child: Text('Learning')),
              DropdownMenuItem(value: 'Practicing', child: Text('Practicing')),
              DropdownMenuItem(value: 'Confident', child: Text('Confident')),
            ],
            onChanged: (value) => setState(() => status = value ?? ''),
          ),
        const SizedBox(height: 16),
        FilledButton(
          onPressed: saving ? null : save,
          child: const Text('Save changes'),
        ),
      ],
    ),
  );
}
