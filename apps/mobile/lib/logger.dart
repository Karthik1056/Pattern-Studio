import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';

import 'coverage_wire.dart';
import 'daily.dart';
import 'paste.dart';
import 'practice_selection.dart';
import 'proxy.dart';
import 'sheet_data.dart';
import 'store.dart';

class Logger extends StatefulWidget {
  const Logger({
    super.key,
    required this.store,
    required this.onSaved,
    this.problem,
    this.initialText = '',
    this.recognitionSeconds,
    this.solveSeconds,
    this.edit,
    this.practice,
    this.hosted,
  });
  final Store store;
  final VoidCallback onSaved;
  final Record? problem;
  final String initialText;
  final int? recognitionSeconds;
  final int? solveSeconds;
  final Record? edit;
  final PracticeLog? practice;
  final GenerationConfig? hosted;

  @override
  State<Logger> createState() => _LoggerState();
}

class _LoggerState extends State<Logger> {
  late final bool _allowsBulk =
      widget.problem == null && widget.practice == null && widget.edit == null;
  late final _draftKey = _allowsBulk
      ? 'free'
      : jsonEncode([
          widget.edit?['id'],
          widget.problem?['id'],
          widget.practice?.context,
          widget.practice?.day,
          widget.practice?.slot,
          widget.practice?.revisionId,
          widget.practice?.revisionNode,
          widget.practice?.surpriseId,
          widget.practice?.blindId,
        ]);
  late final savedDraft = widget.store.get('logger_drafts', _draftKey);
  late final paste = TextEditingController(
    text: savedDraft?['raw'] as String? ?? widget.initialText,
  );
  late int completed = savedDraft?['completed'] as int? ?? 0;
  late String? submission = savedDraft?['submission'] as String?;
  Timer? _draftTimer;
  AppLifecycleListener? _lifecycle;
  bool busy = false;
  String? draftError;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(onPause: _flushDraft);
  }

  @override
  void dispose() {
    _lifecycle?.dispose();
    _draftTimer?.cancel();
    _flushDraft();
    paste.dispose();
    super.dispose();
  }

  Future<void> _writeDraft() {
    final store = widget.store;
    final raw = paste.text;
    final draft =
        raw.isEmpty || (raw == widget.initialText && submission == null)
        ? null
        : {'raw': raw, 'completed': completed, 'submission': submission};
    return store.write(() async {
      if (jsonEncode(store.get('logger_drafts', _draftKey)) !=
          jsonEncode(draft)) {
        await store.commit([store.row('logger_drafts', _draftKey, draft)]);
      }
    });
  }

  void _flushDraft() {
    _draftTimer?.cancel();
    unawaited(
      _writeDraft().catchError((Object _) {
        if (mounted)
          setState(
            () => draftError = 'Could not save this draft on your device.',
          );
      }),
    );
  }

  void _onChanged(String _) {
    setState(() {
      submission = null;
      draftError = null;
    });
    _draftTimer?.cancel();
    _draftTimer = Timer(const Duration(milliseconds: 250), _flushDraft);
  }

  String? sourceId(String source) {
    final match = RegExp(
      r'^(leetcode|cses|codeforces|atcoder)\s+([\w-]+)$',
      caseSensitive: false,
    ).firstMatch(source.trim());
    return match == null
        ? null
        : '${match[1]!.toLowerCase()}:${match[2]!.toLowerCase()}';
  }

  double similarity(String a, String b) {
    final lhs = normalize(a);
    final rhs = normalize(b);
    if (lhs.isEmpty || rhs.isEmpty) return 0;
    if (lhs == rhs) return 1;
    if (lhs.length < 3 || rhs.length < 3) return 0;
    Set<String> runs(String s) => {
      for (var i = 0; i <= s.length - 3; i++) s.substring(i, i + 3),
    };
    final left = runs(lhs), right = runs(rhs);
    return 2 * left.intersection(right).length / (left.length + right.length);
  }

  Future<void> confirm() async {
    if (busy || paste.text.trim().isEmpty) return;
    final split = _allowsBulk ? splitBulk(paste.text) : <String>[];
    final blocks = split.length > 1 ? split : [paste.text];
    final raw = paste.text;
    submission ??= newId();
    _draftTimer?.cancel();
    setState(() {
      draftError = null;
      busy = true;
    });
    try {
      await _writeDraft();
      while (mounted && completed < blocks.length) {
        final id = '$submission:$completed';
        final alreadySaved =
            widget.edit == null && widget.store.get('attempts', id) != null;
        if (!alreadySaved &&
            !await _confirmOne(blocks[completed], id, blocks.length))
          return;
        completed++;
        await _writeDraft();
      }
      if (!mounted) return;
      final store = widget.store;
      final job = 'historical:$submission';
      await store.write(
        () => store.commit([
          if (blocks.length > 1 && store.get('jobs', job) == null)
            store.row('jobs', job, {
              'id': job,
              'origin': 'historical_paste',
              'imported': completed,
              'created_at': DateTime.now().toUtc().toIso8601String(),
              'raw': raw,
            }),
          store.row('logger_drafts', _draftKey, null),
        ]),
      );
      if (!mounted) return;
      paste.clear();
      submission = null;
      completed = 0;
      if (mounted) widget.onSaved();
    } catch (_) {
      if (mounted)
        setState(
          () => draftError = 'Could not update the saved draft. Try again.',
        );
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<bool> _confirmOne(String raw, String id, int total) async {
    final draft = parsePaste(raw);
    final suppliedId = draft.fields['PROBLEM_ID'];
    final declared = RegExp(
      r'^(\w+):(.+)$',
    ).firstMatch(draft.fields['SOURCE_ID'] ?? '');
    final identity =
        sourceId(draft.fields['SOURCE'] ?? '') ??
        (declared == null
            ? platformId(draft.fields['SOURCE'], draft.fields['SOURCE_ID'])
            : platformId(declared[1], declared[2]));
    final bySource = identity == null
        ? null
        : widget.store
              .entries('problems')
              .where(
                (problem) => problemKeys(problem).contains('source:$identity'),
              )
              .firstOrNull;
    final linked =
        widget.problem ??
        (suppliedId == null
            ? bySource
            : widget.store.get('problems', suppliedId));
    if (suppliedId != null && linked == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('This problem ID is missing from your library.'),
        ),
      );
      return false;
    }
    final duplicates = linked == null
        ? widget.store
              .entries('problems')
              .where(
                (problem) =>
                    normalize(problem['title'] as String) ==
                        normalize(draft.title) &&
                    similarity(
                          problem['statement'] as String? ?? '',
                          draft.statement,
                        ) >
                        0.9,
              )
              .toList()
        : <Record>[];
    final saved = await Navigator.push<String>(
      context,
      MaterialPageRoute(
        builder: (_) => Confirmation(
          store: widget.store,
          draft: draft,
          linked: linked,
          duplicate: linked == null && duplicates.isNotEmpty
              ? duplicates.first
              : null,
          recognitionSeconds: widget.recognitionSeconds,
          solveSeconds: widget.solveSeconds,
          edit: widget.edit,
          practice: widget.practice,
          hosted: widget.hosted,
          submissionId: id,
          batchPosition: total > 1
              ? 'Attempt ${completed + 1} of $total'
              : null,
        ),
      ),
    );
    if (!mounted || saved == null) return false;
    if (total > 1) return true;
    final store = widget.store;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          widget.edit == null ? 'Attempt saved' : 'Attempt updated',
        ),
        action: SnackBarAction(
          label: 'Undo',
          onPressed: () async {
            final current = store.get('attempts', saved);
            if (current == null) return;
            try {
              await store.write(
                () => store.commit([store.row('attempts', saved, widget.edit)]),
              );
              if (mounted && widget.problem == null) widget.onSaved();
            } catch (error) {
              if (mounted)
                ScaffoldMessenger.of(
                  context,
                ).showSnackBar(SnackBar(content: Text('Undo failed: $error')));
            }
          },
        ),
      ),
    );
    return true;
  }

  @override
  Widget build(BuildContext context) {
    final blocks = _allowsBulk ? splitBulk(paste.text).length : 1;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        if (widget.problem case final problem?)
          Text(
            widget.practice?.displayTitle ?? problem['title'] as String,
            style: Theme.of(context).textTheme.headlineSmall,
          ),
        const SizedBox(height: 12),
        TextField(
          controller: paste,
          onChanged: _onChanged,
          readOnly: busy || completed > 0,
          minLines: 10,
          maxLines: 24,
          keyboardType: TextInputType.multiline,
          decoration: const InputDecoration(
            labelText: 'Problem, code, and notes',
            alignLabelWithHint: true,
            border: OutlineInputBorder(),
            hintText:
                'TITLE: My practice problem\nRECOGNITION: 2m\nCODE:\n…\nNOTES:\n…',
          ),
        ),
        const SizedBox(height: 16),
        if (draftError case final message?) Text(message),
        if (blocks > 1)
          Text(
            completed == 0
                ? '$blocks historical attempts to review'
                : '$completed of $blocks attempts saved',
          ),
        FilledButton.icon(
          onPressed: busy ? null : confirm,
          icon: const Icon(Icons.fact_check_outlined),
          label: Text(
            blocks > 1 ? 'Review historical attempts' : 'Review and save',
          ),
        ),
        if (completed > 0)
          TextButton(
            onPressed: busy
                ? null
                : () {
                    setState(() {
                      completed = 0;
                      submission = null;
                      paste.clear();
                    });
                    _flushDraft();
                  },
            child: const Text('Discard remaining draft'),
          ),
        const ExpansionTile(
          title: Text('Paste format'),
          children: [
            Padding(
              padding: EdgeInsets.all(12),
              child: SelectableText(
                'TITLE: …\nSOURCE: …\nSUBPATTERN: …\nRECOGNITION: 45s\nTIME: 35m\nHINTS: 0\nCONFIDENCE: 3\nDESCRIPTION:\n…\nCODE:\n…\nNOTES:\n…',
              ),
            ),
            ListTile(
              title: Text(
                'For historical attempts, put ===== on its own line between pastes.',
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class Confirmation extends StatefulWidget {
  const Confirmation({
    super.key,
    required this.store,
    required this.draft,
    this.linked,
    this.duplicate,
    this.recognitionSeconds,
    this.solveSeconds,
    this.edit,
    this.practice,
    this.hosted,
    this.submissionId,
    this.batchPosition,
  });
  final Store store;
  final PasteDraft draft;
  final Record? linked;
  final Record? duplicate;
  final int? recognitionSeconds;
  final int? solveSeconds;
  final Record? edit;
  final PracticeLog? practice;
  final GenerationConfig? hosted;
  final String? submissionId;
  final String? batchPosition;

  @override
  State<Confirmation> createState() => _ConfirmationState();
}

class _ConfirmationState extends State<Confirmation> {
  final form = GlobalKey<FormState>();
  late final attemptId = widget.submissionId ?? newId();
  final problemId = newId();
  late final Map<String, TextEditingController> fields;
  late String? primary;
  late String result;
  late bool bruteFirst;
  late List<String> secondary;
  late List<Record> oldMistakes;
  late bool reuse = widget.duplicate != null;
  bool saving = false;
  bool suggesting = false;
  String? suggestionError;
  Record? aiSuggestion;
  String? error;
  String category = 'logic';

  static const results = [
    'solved',
    'solved_with_hints',
    'needed_solution',
    'abandoned',
  ];

  Record? get existing => widget.linked ?? (reuse ? widget.duplicate : null);
  bool get hidden => widget.practice?.hiddenPattern != null;
  bool get fixedRecognition =>
      hidden ||
      widget.practice?.blindId != null ||
      widget.edit?['blind_id'] != null;

  Future<void> requestSuggestion() async {
    if (suggesting || saving) return;
    final draft = widget.draft;
    final selected = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: const Text('AI label suggestion'),
        content: const Text(
          'Send the pasted title and statement to your hosted proxy and Gemini. You can include code for complexity and risk suggestions.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog),
            child: const Text('Cancel'),
          ),
          if (draft.statement.isNotEmpty)
            TextButton(
              onPressed: () => Navigator.pop(dialog, false),
              child: const Text('Send statement'),
            ),
          if (draft.code.isNotEmpty)
            FilledButton(
              onPressed: () => Navigator.pop(dialog, true),
              child: const Text('Include code'),
            ),
        ],
      ),
    );
    if (selected == null || !mounted) return;
    setState(() {
      suggesting = true;
      suggestionError = null;
    });
    try {
      final payload = await (widget.hosted ?? GenerationConfig()).json(
        'POST',
        '/api/classify',
        body: {
          'title': draft.title,
          'statement': draft.statement,
          if (selected) 'code': draft.code,
          if (draft.language case final language?) 'language': language,
        },
      );
      final suggestion = reviewedSuggestion(
        payload,
        widget.store.validSubpattern,
      );
      final id = newId();
      await widget.store.write(
        () => widget.store.commit([
          widget.store.row('llm_calls', id, {
            'id': id,
            'response_hash': suggestion['response_hash'],
            'created_at': DateTime.now().toUtc().toIso8601String(),
          }),
        ]),
      );
      if (mounted) setState(() => aiSuggestion = suggestion);
    } catch (failure) {
      if (mounted)
        setState(() {
          suggestionError = failure is FormatException
              ? failure.message
              : 'AI suggestions are unavailable. You can confirm the labels below.';
        });
    } finally {
      if (mounted) setState(() => suggesting = false);
    }
  }

  Widget _suggestionCard(Record suggestion) {
    final id = suggestion['primary_subpattern'] as String?;
    final confidence = suggestion['confidence'] as num;
    final label = id == null
        ? null
        : widget.store.nodes.firstWhere((n) => n['id'] == id)['name'];
    final estimates = <String, String>{
      for (final (field, key) in [
        ('Time complexity', 'time_complexity'),
        ('Space complexity', 'space_complexity'),
        ('Language', 'language'),
      ])
        if (suggestion[key] case final String value
            when value.trim().isNotEmpty)
          field: value,
    };
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label == null
                  ? 'AI found no matching sub-pattern'
                  : 'AI suggests $label',
            ),
            if (confidence < 0.5) const Text('Low confidence'),
            if (label != null)
              TextButton(
                onPressed: () => setState(() {
                  primary = id;
                  secondary = (suggestion['secondary_subpatterns'] as List)
                      .cast<String>()
                      .toList();
                  error = null;
                }),
                child: const Text('Use suggested labels'),
              ),
            for (final entry in estimates.entries)
              Text('${entry.key} · ${entry.value}'),
            if (estimates.isNotEmpty)
              TextButton(
                onPressed: () => setState(() {
                  for (final entry in estimates.entries) {
                    fields[entry.key]!.text = entry.value;
                  }
                }),
                child: const Text('Use estimates'),
              ),
            for (final risk
                in (suggestion['bugs_or_risks'] as List? ?? [])
                    .whereType<Record>())
              if (risk['text'] case final String text)
                Text('Possible issue · $text'),
          ],
        ),
      ),
    );
  }

  @override
  void initState() {
    super.initState();
    final draft = widget.draft;
    final edit = widget.edit;
    final label = draft.fields['SUBPATTERN'] ?? '';
    primary =
        widget.practice?.hiddenPattern ??
        edit?['subpattern_id'] as String? ??
        widget.store.matchSubpattern(label, pattern: draft.fields['PATTERN']);
    if (primary == null && label.isNotEmpty) {
      primary =
          widget.store.get(
                'coverage_decisions',
                coverageKey('paste', label),
              )?['node_id']
              as String?;
    }
    if (label.isEmpty && widget.linked?['slot_index'] != 8) {
      primary ??=
          widget.practice?.suggested ??
          widget.linked?['target_subpattern_id'] as String?;
    }
    result =
        edit?['result'] as String? ??
        draft.fields['RESULT']?.toLowerCase() ??
        'solved';
    if (!results.contains(result)) result = 'solved';
    bruteFirst = edit?['brute_first'] as bool? ?? false;
    secondary =
        (edit?['secondary'] as List? ?? widget.practice?.secondary ?? [])
            .cast<String>()
            .toList();
    oldMistakes = (edit?['mistakes'] as List? ?? []).cast<Record>().toList();
    final values = <String, String>{
      'Title':
          widget.practice?.displayTitle ??
          existing?['title'] as String? ??
          draft.title,
      'Source':
          existing?['source'] as String? ?? draft.fields['SOURCE'] ?? 'pasted',
      'Source ID':
          existing?['source_id'] as String? ?? draft.fields['SOURCE_ID'] ?? '',
      'Practice date': draft.fields['DATE'] ?? '',
      'Topic': edit?['topic'] as String? ?? draft.fields['TOPIC'] ?? '',
      'Difficulty':
          existing?['difficulty'] as String? ??
          draft.fields['DIFFICULTY'] ??
          '',
      'Language':
          edit?['language'] as String? ??
          draft.language ??
          (widget.edit == null
              ? widget.store.preferences['language'] as String
              : ''),
      'Time complexity':
          edit?['time_complexity'] as String? ??
          draft.fields['TIME_COMPLEXITY'] ??
          '',
      'Space complexity':
          edit?['space_complexity'] as String? ??
          draft.fields['SPACE_COMPLEXITY'] ??
          '',
      'Recognition time': formatSeconds(
        (fixedRecognition ? widget.practice?.recognition : null) ??
            edit?['recognition_seconds'] as int? ??
            draft.recognitionSeconds ??
            widget.recognitionSeconds,
      ),
      'Solve time': formatSeconds(
        widget.practice?.solveSeconds ??
            edit?['solve_seconds'] as int? ??
            draft.solveSeconds ??
            widget.solveSeconds,
      ),
      'Confidence':
          edit?['confidence']?.toString() ?? draft.fields['CONFIDENCE'] ?? '',
      'Hint level': widget.practice?.hard == true
          ? '0'
          : edit?['hints']?.toString() ??
                draft.fields['HINTS'] ??
                (widget.practice?.hintLevel ?? 0).toString(),
      'Code': edit?['code'] as String? ?? draft.code,
      'Notes': edit?['notes'] as String? ?? draft.fields['NOTES'] ?? '',
      'Mistake': '',
    };
    fields = values.map(
      (key, value) => MapEntry(key, TextEditingController(text: value)),
    );
  }

  String formatSeconds(int? value) => value == null ? '' : '${value}s';
  String value(String key) => fields[key]!.text.trim();
  String? optional(String key) => value(key).isEmpty ? null : value(key);

  @override
  void dispose() {
    for (final controller in fields.values) {
      controller.dispose();
    }
    super.dispose();
  }

  Future<void> save() async {
    if (saving || !form.currentState!.validate()) return;
    if (primary == null) {
      setState(() => error = 'Choose a primary sub-pattern.');
      return;
    }
    setState(() {
      saving = true;
      error = null;
    });
    final source = value('Source').isEmpty ? 'pasted' : value('Source');
    final platform = RegExp(
      r'^(leetcode|cses|codeforces|atcoder)\s+([\w-]+)$',
      caseSensitive: false,
    ).firstMatch(source);
    final saved = existing;
    final problem = saved != null
        ? {
            ...saved,
            if (nonEmpty(saved['statement']) == null &&
                widget.draft.statement.isNotEmpty)
              'statement': widget.draft.statement,
            if (nonEmpty(saved['difficulty']) == null &&
                optional('Difficulty') != null)
              'difficulty': optional('Difficulty')!.toLowerCase(),
          }
        : <String, dynamic>{
            'id': problemId,
            'title': value('Title'),
            'source': platform?[1]?.toLowerCase() ?? source,
            'source_id':
                optional('Source ID') ??
                (platform == null
                    ? null
                    : '${platform[1]!.toLowerCase()}:${platform[2]!.toLowerCase()}'),
            'statement': widget.draft.statement,
            'difficulty': optional('Difficulty')?.toLowerCase(),
          };
    final practice = widget.practice;
    final now = DateTime.now();
    final recognitionSeconds = fixedRecognition
        ? (practice?.recognition ?? widget.edit?['recognition_seconds'])
        : duration(value('Recognition time'));
    final data = <String, dynamic>{
      ...?widget.edit,
      'id': widget.edit?['id'] ?? attemptId,
      'problem_id': problem['id'],
      'subpattern_id': primary,
      'secondary': secondary.where((id) => id != primary).toList(),
      'topic': optional('Topic'),
      'difficulty': widget.edit?['difficulty'] ?? problem['difficulty'],
      'created_at': widget.edit?['created_at'] ?? now.toUtc().toIso8601String(),
      'local_day':
          widget.edit?['local_day'] ??
          (widget.edit == null
              ? (_canSetDate ? optional('Practice date') : null) ??
                    localDay(now)
              : attemptDay(widget.edit!)),
      'recognition_seconds': recognitionSeconds,
      'solve_seconds': practice?.solveSeconds ?? duration(value('Solve time')),
      'language': optional('Language'),
      'time_complexity': optional('Time complexity'),
      'space_complexity': optional('Space complexity'),
      'code': fields['Code']!.text,
      'notes': fields['Notes']!.text,
      'raw_paste': widget.edit?['raw_paste'] ?? widget.draft.raw,
      'result': result,
      'hints': practice?.hard == true
          ? 0
          : (int.tryParse(value('Hint level')) ?? 0).clamp(
              practice?.hintLevel ?? 0,
              3,
            ),
      'confidence': int.tryParse(value('Confidence')),
      'brute_first': bruteFirst,
      'mistakes': [
        ...oldMistakes,
        if (value('Mistake').isNotEmpty)
          {'category': category, 'text': value('Mistake')},
      ],
      'context':
          practice?.context ??
          widget.edit?['context'] ??
          (problem['batch_id'] == null ? 'free' : 'pattern_ladder'),
      if (aiSuggestion?['primary_subpattern'] case final String suggested) ...{
        'suggested_node_id': suggested,
        'label_suggestion_source': 'llm',
        'label_response_hash': aiSuggestion!['response_hash'],
      },
      if (practice?.day != null) 'daily_day': practice!.day,
      if (practice?.slot != null) 'daily_slot': practice!.slot,
      if (practice?.revisionId != null) ...{
        'revision_id': practice!.revisionId,
        'revision_node': practice.revisionNode,
      },
      if (practice?.surpriseId != null) ...{
        'surprise_id': practice!.surpriseId,
        'recognition_mode': 'resurface',
        'guessed_node_id': practice.guess,
        'guess_before_hint': practice.guessMade,
        'guess_correct': practice.guess == null
            ? null
            : practice.guess == primary,
      },
      if (practice?.blindId != null) ...{
        'blind_id': practice!.blindId,
        'recognition_mode': 'blind',
        'guessed_node_id': practice.guess,
        'guess_before_hint': true,
      },
    };
    try {
      if (widget.edit == null) {
        await widget.store.saveAttempt(
          problem,
          data,
          unmatchedLabel: _unmatchedLabel,
        );
      } else {
        await widget.store.editAttempt(data);
      }
      if (mounted) Navigator.pop(context, data['id'] as String);
    } catch (failure) {
      if (mounted)
        setState(() {
          saving = false;
          error = 'Could not save: $failure';
        });
    }
  }

  String? get _unmatchedLabel {
    final draft = widget.draft;
    final label = draft.fields['SUBPATTERN'];
    if (hidden ||
        widget.edit != null ||
        label == null ||
        label.isEmpty ||
        widget.store.matchSubpattern(label, pattern: draft.fields['PATTERN']) !=
            null ||
        widget.store.get('coverage_decisions', coverageKey('paste', label)) !=
            null)
      return null;
    return label;
  }

  Future<void> _queueLabel(String label) async {
    try {
      final store = widget.store;
      await store.write(() async {
        if (store.unmatchedPaste(label) case final row?)
          await store.commit([row]);
      });
      if (mounted) setState(() {});
    } catch (_) {
      if (mounted)
        setState(() => error = 'Could not add the label to the inbox.');
    }
  }

  Widget textField(
    String key, {
    int lines = 1,
    String? Function(String?)? validator,
  }) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: TextFormField(
      controller: fields[key],
      readOnly:
          (existing != null &&
              ['Title', 'Source', 'Source ID'].contains(key)) ||
          (existing?['difficulty'] != null && key == 'Difficulty') ||
          (fixedRecognition && key == 'Recognition time') ||
          (hidden && key == 'Solve time'),
      minLines: lines,
      maxLines: lines == 1 ? 1 : lines + 8,
      validator: validator,
      decoration: InputDecoration(
        labelText: key,
        border: const OutlineInputBorder(),
      ),
    ),
  );

  String? validDuration(String? value) =>
      value != null && value.trim().isNotEmpty && duration(value) == null
      ? 'Use 45s, 4m, or 1h20m.'
      : null;

  bool get _canSetDate =>
      widget.practice == null &&
      widget.edit == null &&
      (widget.batchPosition != null || widget.draft.fields.containsKey('DATE'));

  String? _validDate(String? value) {
    final date = nonEmpty(value);
    if (date == null) return null;
    if (!validLocalDay(date) || date.compareTo(localDay(DateTime.now())) > 0) {
      return 'Use a past or current date in YYYY-MM-DD format.';
    }
    return null;
  }

  String? range(String? input, int min, int max) {
    if (input == null || input.trim().isEmpty) return null;
    final value = int.tryParse(input.trim());
    return value == null || value < min || value > max
        ? 'Enter $min to $max.'
        : null;
  }

  @override
  Widget build(BuildContext context) {
    final draft = widget.draft;
    final hints = complexityHints(draft.code);
    final unknown = _unmatchedLabel;
    return Scaffold(
      appBar: AppBar(title: const Text('Confirm attempt')),
      body: Form(
        key: form,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            if (widget.batchPosition case final position?) Text(position),
            if (widget.duplicate case final duplicate?)
              SwitchListTile(
                title: Text('Add attempt to ${duplicate['title']}'),
                subtitle: const Text(
                  'The source or statement matches an existing problem.',
                ),
                value: reuse,
                onChanged: (next) => setState(() {
                  reuse = next;
                  fields['Title']!.text = next
                      ? duplicate['title'] as String
                      : draft.title;
                }),
              ),
            if (unknown != null) ...[
              Text('Unmatched label: $unknown'),
              if (widget.store.unmatchedPaste(unknown) != null)
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton(
                    onPressed: () => _queueLabel(unknown),
                    child: const Text('Add pasted label to inbox'),
                  ),
                )
              else
                const Text('In the unmapped inbox'),
            ],
            if (!fixedRecognition &&
                widget.edit == null &&
                (draft.statement.isNotEmpty || draft.code.isNotEmpty))
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  onPressed: suggesting || saving ? null : requestSuggestion,
                  icon: const Icon(Icons.auto_awesome_outlined),
                  label: Text(
                    suggesting
                        ? 'Requesting suggestion…'
                        : 'Suggest labels with AI',
                  ),
                ),
              ),
            if (suggestionError case final message?) Text(message),
            if (aiSuggestion case final suggestion?)
              _suggestionCard(suggestion),
            for (final warning in draft.warnings) Text(warning),
            textField(
              'Title',
              validator: (value) =>
                  value?.trim().isNotEmpty == true ? null : 'Enter a title.',
            ),
            textField('Source'),
            textField('Source ID'),
            if (_canSetDate) textField('Practice date', validator: _validDate),
            if (!hidden)
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Primary sub-pattern'),
                subtitle: Text(
                  primary == null
                      ? 'Choose a sub-pattern'
                      : widget.store.nodes.firstWhere(
                              (n) => n['id'] == primary,
                            )['name']
                            as String,
                ),
                trailing: const Icon(Icons.search),
                onTap: () async {
                  final selected = await chooseSubpattern(
                    context,
                    widget.store,
                  );
                  if (selected != null && mounted)
                    setState(() {
                      primary = selected;
                      error = null;
                    });
                },
              ),
            if (!hidden && primary == null)
              Wrap(
                spacing: 6,
                children: [
                  for (final item in widget.store.suggest(draft))
                    ActionChip(
                      label: Text(item['name'] as String),
                      onPressed: () =>
                          setState(() => primary = item['id'] as String),
                    ),
                ],
              ),
            if (!hidden)
              Wrap(
                spacing: 6,
                children: [
                  for (final id in secondary)
                    InputChip(
                      label: Text(id),
                      onDeleted: () => setState(() => secondary.remove(id)),
                    ),
                  ActionChip(
                    label: const Text('Add secondary'),
                    onPressed: () async {
                      final id = await chooseSubpattern(context, widget.store);
                      if (id != null &&
                          mounted &&
                          id != primary &&
                          !secondary.contains(id)) {
                        setState(() => secondary.add(id));
                      }
                    },
                  ),
                ],
              ),
            const SizedBox(height: 8),
            for (final key in [
              'Topic',
              'Difficulty',
              'Language',
              'Time complexity',
              'Space complexity',
            ])
              textField(key),
            for (final hint in hints)
              ListTile(contentPadding: EdgeInsets.zero, title: Text(hint)),
            textField('Recognition time', validator: validDuration),
            textField('Solve time', validator: validDuration),
            textField('Confidence', validator: (value) => range(value, 1, 5)),
            if (widget.practice?.hard != true)
              textField(
                'Hint level',
                validator: (value) =>
                    range(value, widget.practice?.hintLevel ?? 0, 3),
              ),
            DropdownButtonFormField<String>(
              initialValue: result,
              decoration: const InputDecoration(labelText: 'Result'),
              items: results
                  .map(
                    (value) => DropdownMenuItem(
                      value: value,
                      child: Text(value.replaceAll('_', ' ')),
                    ),
                  )
                  .toList(),
              onChanged: (value) => setState(() => result = value ?? result),
            ),
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Wrote the brute force first'),
              value: bruteFirst,
              onChanged: (value) => setState(() => bruteFirst = value ?? false),
            ),
            textField('Code', lines: 4),
            textField('Notes', lines: 2),
            DropdownButtonFormField<String>(
              initialValue: category,
              decoration: const InputDecoration(labelText: 'Mistake category'),
              items:
                  [
                        'logic',
                        'boundary',
                        'pointer_order',
                        'state_update',
                        'complexity',
                        'edge_case',
                        'wrong_pattern',
                        'syntax',
                      ]
                      .map(
                        (value) => DropdownMenuItem(
                          value: value,
                          child: Text(value.replaceAll('_', ' ')),
                        ),
                      )
                      .toList(),
              onChanged: (value) =>
                  setState(() => category = value ?? category),
            ),
            const SizedBox(height: 12),
            for (final entry in oldMistakes)
              ListTile(
                title: Text(entry['text'] as String),
                subtitle: Text(entry['category'] as String),
                trailing: IconButton(
                  icon: const Icon(Icons.close),
                  onPressed: () => setState(() => oldMistakes.remove(entry)),
                ),
              ),
            textField('Mistake'),
            ExpansionTile(
              title: const Text('Original paste'),
              children: [
                SelectableText(
                  widget.edit?['raw_paste'] as String? ?? draft.raw,
                ),
              ],
            ),
            if (error != null)
              Text(
                error!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            FilledButton(
              onPressed: saving ? null : save,
              child: Text(saving ? 'Saving…' : 'Save attempt'),
            ),
          ],
        ),
      ),
    );
  }
}

Future<String?> chooseSubpattern(BuildContext context, Store store) =>
    showSearch<String?>(context: context, delegate: _SubpatternSearch(store));

class _SubpatternSearch extends SearchDelegate<String?> {
  _SubpatternSearch(this.store);
  final Store store;

  @override
  Widget buildLeading(BuildContext context) =>
      BackButton(onPressed: () => close(context, null));
  @override
  List<Widget> buildActions(BuildContext context) => [
    IconButton(
      onPressed: () => query = '',
      icon: const Icon(Icons.clear),
      tooltip: 'Clear search',
    ),
  ];
  @override
  Widget buildResults(BuildContext context) => buildSuggestions(context);
  @override
  Widget buildSuggestions(BuildContext context) {
    final candidates = (query.isEmpty ? store.subpatterns : store.search(query))
        .where((node) => node['kind'] == 'subpattern')
        .toList();
    return ListView.builder(
      itemCount: candidates.length,
      itemBuilder: (context, index) {
        final node = candidates[index];
        return ListTile(
          title: Text(node['name'] as String),
          subtitle: Text(node['id'] as String),
          onTap: () => close(context, node['id'] as String),
        );
      },
    );
  }
}
