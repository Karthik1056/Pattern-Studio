import 'dart:convert';

import 'package:flutter/material.dart';

import 'coverage.dart';
import 'logger.dart';
import 'paste.dart';
import 'practice_selection.dart';
import 'practice_pages.dart' show LeetCodeTopics;
import 'proxy.dart';
import 'store.dart';
import 'studio.dart' show askForText, notice;

const _sourceNames = {
  'leetcode': 'LeetCode references',
  'codeforces': 'Codeforces',
  'atcoder': 'AtCoder Problems',
  'cses': 'CSES sections',
  'cp_algorithms': 'cp-algorithms',
  'neetcode': 'NeetCode',
  'striver': 'Striver A2Z',
  'interview': 'Interview lists',
  'paste': 'Pasted label',
};

class CoveragePage extends StatefulWidget {
  const CoveragePage({super.key, required this.store, required this.proxy});
  final Store store;
  final GenerationConfig proxy;

  @override
  State<CoveragePage> createState() => _CoveragePageState();
}

class _CoveragePageState extends State<CoveragePage> {
  late final coverage = Coverage(widget.store);
  bool refreshing = false;
  String? error;
  final suggesting = <String>{};
  final suggestions = <String, String>{};

  Future<void> refresh() async {
    if (refreshing) return;
    final store = widget.store;
    final preferences = store.preferences;
    final enabled = hostedSources
        .where((source) => preferences[source] == true)
        .toList();
    if (enabled.isEmpty) {
      notice(context, 'Enable a metadata source in Settings.');
      return;
    }
    final now = DateTime.now().toUtc();
    final previous = recordTime(
      store.get('source_refresh', 'manual') ?? {},
      'at',
    );
    final delay = Duration(minutes: preferences['refresh_minutes'] as int);
    if (previous != null &&
        !now.isBefore(previous) &&
        now.difference(previous) < delay) {
      final remaining = (delay - now.difference(previous)).inSeconds;
      notice(context, 'Try again in ${remaining + 1} seconds.');
      return;
    }
    setState(() {
      refreshing = true;
      error = null;
    });
    try {
      await store.write(
        () => store.commit([
          store.row('source_refresh', 'manual', {'at': now.toIso8601String()}),
        ]),
      );
      await coverage.saveReport(
        await widget.proxy.json(
          'POST',
          Uri(
            path: '/api/coverage/refresh',
            queryParameters: enabled.length == hostedSources.length
                ? null
                : {'source': enabled},
          ).toString(),
        ),
      );
    } catch (failure) {
      try {
        await coverage.markRefreshFailed();
      } catch (_) {
        // The last good report remains available when storage is inaccessible.
      }
      error = failure is FormatException
          ? failure.message
          : 'Could not refresh sources. Saved coverage is still available.';
    } finally {
      if (mounted) setState(() => refreshing = false);
    }
  }

  Future<void> resolve(Record gap, {required bool ignore}) async {
    try {
      if (ignore) {
        final reason = await askForText(
          context,
          'Ignore ${gap['label']}',
          'Reason',
          '',
        );
        if (reason == null || !mounted) return;
        await coverage.resolve(gap, reason: reason);
      } else {
        final node = await chooseSubpattern(context, widget.store);
        if (node == null || !mounted) return;
        await coverage.resolve(gap, node: node);
      }
      if (mounted) setState(() {});
    } catch (failure) {
      if (mounted) notice(context, failure.toString());
    }
  }

  Future<void> suggestMapping(Record gap) async {
    final label = gap['label'] as String;
    final key = '${gap['source']}:$label';
    if (!suggesting.add(key)) return;
    setState(() {});
    try {
      final examples = (gap['examples'] as List? ?? [])
          .cast<Record>()
          .map((row) => row['title'] as String)
          .join(', ');
      final result = reviewedSuggestion(
        await widget.proxy.json(
          'POST',
          '/api/classify',
          body: {
            'title': label,
            'statement':
                'Suggest the closest taxonomy sub-pattern for the public metadata tag '
                '"$label" from ${_sourceNames[gap['source']]}. Sample titles: $examples.',
          },
        ),
        widget.store.validSubpattern,
      );
      final identifier = newId();
      await widget.store.write(
        () => widget.store.commit([
          widget.store.row('llm_calls', identifier, {
            'id': identifier,
            'response_hash': result['response_hash'],
            'created_at': DateTime.now().toUtc().toIso8601String(),
          }),
        ]),
      );
      if (!mounted) return;
      if (result['primary_subpattern'] case final String node) {
        suggestions[key] = node;
      } else {
        notice(context, 'AI found no suitable mapping.');
      }
    } catch (_) {
      if (mounted)
        notice(
          context,
          'AI suggestions are unavailable. You can map the label manually.',
        );
    } finally {
      suggesting.remove(key);
      if (mounted) setState(() {});
    }
  }

  Future<void> createPattern(Record gap) async {
    final patterns = widget.store.nodes
        .where((node) => node['kind'] == 'pattern')
        .toList();
    String? parent;
    var name = '';
    var definition = '';
    final selection = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: const Text('Create and map sub-pattern'),
        content: SizedBox(
          width: 360,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                DropdownButtonFormField<String>(
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: 'Parent pattern',
                  ),
                  items: [
                    for (final pattern in patterns)
                      DropdownMenuItem(
                        value: pattern['id'] as String,
                        child: Text(
                          pattern['name'] as String,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                  ],
                  onChanged: (value) => parent = value,
                ),
                TextField(
                  onChanged: (value) => name = value,
                  decoration: const InputDecoration(labelText: 'Name'),
                ),
                TextField(
                  onChanged: (value) => definition = value,
                  decoration: const InputDecoration(labelText: 'Definition'),
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialog, true),
            child: const Text('Create and map'),
          ),
        ],
      ),
    );
    if (selection != true || !mounted) return;
    if (parent == null || name.trim().isEmpty || definition.trim().isEmpty) {
      notice(context, 'Choose a parent and enter a name and definition.');
      return;
    }
    try {
      await widget.store.createSubpattern(
        parent!,
        name,
        definition: definition,
        coverageItem: gap,
      );
      if (mounted) setState(() {});
    } catch (_) {
      if (mounted) notice(context, 'Could not create the sub-pattern.');
    }
  }

  Future<void> useSuggestedMapping(Record gap, String node) async {
    try {
      await coverage.resolve(gap, node: node);
      if (mounted) setState(() {});
    } catch (_) {
      if (mounted) notice(context, 'Could not save the mapping.');
    }
  }

  Future<void> exportDecisions() async {
    try {
      await platform.invokeMethod<void>('export', {
        'name': 'coverage-decisions.json',
        'mime': 'application/json',
        'text': const JsonEncoder.withIndent('  ').convert(
          coverage.decisions.where((row) => row['source'] != 'paste').toList(),
        ),
      });
    } catch (_) {
      if (mounted) notice(context, 'Could not export mapping decisions.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final statuses = {
      'static': 'Bundled reference',
      'fresh': 'Current snapshot',
      'stale': 'Stale snapshot',
      'disabled': 'Sync disabled',
      'unavailable': 'Unavailable',
    };
    return Scaffold(
      appBar: AppBar(
        title: const Text('Source coverage'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            tooltip: 'Refresh sources',
            onPressed: refreshing ? null : refresh,
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (refreshing) const LinearProgressIndicator(),
          if (error case final message?) Text(message),
          for (final row in coverage.sources)
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(_sourceNames[row['id']] ?? row['id'].toString()),
              subtitle: Text(
                [
                  statuses[row['status']] ?? 'Unavailable',
                  if (recordTime(row, 'fetched_at') case final date?)
                    'Fetched ${localDay(date.toLocal())}',
                  if (row['problems'] case final int count) '$count problems',
                  if (row['tags'] case final int count)
                    '${row['mapped']} of $count mapped · ${row['unmapped']} unmapped'
                        '${row['ignored'] == 0 ? '' : ' · ${row['ignored']} ignored'}',
                  if (row['id'] == 'atcoder')
                    'This source supplies problem metadata without topic tags.',
                  if (row['error'] case final String error) error,
                ].join('\n'),
              ),
              trailing: row['id'] == 'leetcode'
                  ? IconButton(
                      tooltip: 'Browse LeetCode reference tags',
                      icon: const Icon(Icons.search),
                      onPressed: () => Navigator.push<void>(
                        context,
                        MaterialPageRoute(
                          builder: (_) => LeetCodeTopics(store: widget.store),
                        ),
                      ),
                    )
                  : hostedSources.contains(row['id']) &&
                        widget.store.preferences[row['id']] == true
                  ? IconButton(
                      tooltip: 'Browse ${_sourceNames[row['id']]}',
                      icon: const Icon(Icons.search),
                      onPressed: () => Navigator.push<void>(
                        context,
                        MaterialPageRoute(
                          builder: (_) => _MetadataPage(
                            coverage: coverage,
                            proxy: widget.proxy,
                            source: row['id'] as String,
                          ),
                        ),
                      ),
                    )
                  : null,
            ),
          const Divider(),
          Text('Unmapped inbox', style: Theme.of(context).textTheme.titleLarge),
          if (coverage.inbox.isEmpty)
            const Text('No unresolved labels in the available data.'),
          for (final gap in coverage.inbox)
            ExpansionTile(
              tilePadding: EdgeInsets.zero,
              title: Text(gap['label'] as String),
              subtitle: Text(
                _sourceNames[gap['source']] ?? gap['source'].toString(),
              ),
              children: [
                if (gap['note'] case final String note)
                  ListTile(title: Text(note), contentPadding: EdgeInsets.zero),
                for (final example
                    in (gap['examples'] as List? ?? []).whereType<Record>())
                  ListTile(
                    title: Text(example['title'] as String),
                    trailing: const Icon(Icons.open_in_new),
                    onTap: () async {
                      try {
                        await platform.invokeMethod<void>(
                          'openUrl',
                          example['url'],
                        );
                      } catch (_) {
                        if (context.mounted)
                          notice(context, 'Could not open the problem link.');
                      }
                    },
                  ),
                Wrap(
                  spacing: 4,
                  children: [
                    TextButton(
                      onPressed: () => resolve(gap, ignore: false),
                      child: const Text('Map to sub-pattern'),
                    ),
                    TextButton(
                      onPressed: () => createPattern(gap),
                      child: const Text('Create sub-pattern'),
                    ),
                    TextButton(
                      onPressed: () => resolve(gap, ignore: true),
                      child: const Text('Ignore with reason'),
                    ),
                  ],
                ),
                if (suggestions['${gap['source']}:${gap['label']}']
                    case final String node)
                  TextButton(
                    onPressed: () => useSuggestedMapping(gap, node),
                    child: Text(
                      'Map to ${widget.store.nodes.firstWhere((n) => n['id'] == node)['name']}',
                    ),
                  )
                else if ((gap['examples'] as List? ?? []).isNotEmpty)
                  TextButton(
                    onPressed:
                        suggesting.contains('${gap['source']}:${gap['label']}')
                        ? null
                        : () => suggestMapping(gap),
                    child: const Text('Ask AI about this tag'),
                  ),
              ],
            ),
          if (coverage.decisions.isNotEmpty) ...[
            ExpansionTile(
              tilePadding: EdgeInsets.zero,
              title: const Text('Saved mapping decisions'),
              children: [
                for (final decision in coverage.decisions)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(decision['label'] as String),
                    subtitle: Text(
                      (decision['node_id'] ?? decision['reason']).toString(),
                    ),
                    trailing: IconButton(
                      tooltip: 'Reopen label',
                      icon: const Icon(Icons.undo),
                      onPressed: () async {
                        try {
                          await coverage.reopen(decision['id'] as String);
                          if (mounted) setState(() {});
                        } catch (_) {
                          if (context.mounted)
                            notice(context, 'Could not reopen the label.');
                        }
                      },
                    ),
                  ),
              ],
            ),
            TextButton.icon(
              onPressed: exportDecisions,
              icon: const Icon(Icons.download_outlined),
              label: const Text('Export mapping decisions'),
            ),
          ],
        ],
      ),
    );
  }
}

class _MetadataPage extends StatefulWidget {
  const _MetadataPage({
    required this.coverage,
    required this.proxy,
    required this.source,
  });
  final Coverage coverage;
  final GenerationConfig proxy;
  final String source;

  @override
  State<_MetadataPage> createState() => _MetadataPageState();
}

class _MetadataPageState extends State<_MetadataPage> {
  final query = TextEditingController();
  late Future<Record> results = load();
  final saving = <String>{};

  Future<Record> load() => widget.proxy.json(
    'GET',
    Uri(
      path: '/api/metadata',
      queryParameters: {'source': widget.source, 'q': query.text.trim()},
    ).toString(),
  );

  @override
  void dispose() {
    query.dispose();
    super.dispose();
  }

  Future<void> add(Record problem) async {
    final id = problem['source_id'] as String;
    if (!saving.add(id)) return;
    setState(() {});
    try {
      final count = await widget.coverage.addToSheet(problem);
      if (mounted)
        notice(
          context,
          count == 0 ? 'Already saved in Sheets.' : 'Saved to Sheets.',
        );
    } catch (_) {
      if (mounted) notice(context, 'Could not save this problem reference.');
    } finally {
      saving.remove(id);
      if (mounted) setState(() {});
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(_sourceNames[widget.source]!)),
    body: ListView(
      padding: const EdgeInsets.all(16),
      children: [
        TextField(
          controller: query,
          textInputAction: TextInputAction.search,
          maxLength: 120,
          decoration: InputDecoration(
            labelText: 'Title, problem ID, or tag',
            suffixIcon: IconButton(
              tooltip: 'Search',
              icon: const Icon(Icons.search),
              onPressed: () => setState(() => results = load()),
            ),
          ),
          onSubmitted: (_) => setState(() => results = load()),
        ),
        FutureBuilder(
          future: results,
          builder: (context, snapshot) {
            if (snapshot.connectionState != ConnectionState.done)
              return const LinearProgressIndicator();
            if (snapshot.hasError)
              return const Text('Could not load metadata from the proxy.');
            final value = snapshot.data!;
            final problems = (value['problems'] as List? ?? [])
                .whereType<Record>()
                .toList();
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (value['status'] == 'stale' ||
                    value['status'] == 'disabled' && problems.isNotEmpty)
                  const Text('Showing the last saved source snapshot.'),
                if (problems.isEmpty)
                  Text(
                    value['fetched_at'] == null
                        ? 'Metadata is unavailable. Enable and refresh this source on the proxy.'
                        : 'No matching problems.',
                  ),
                if (value['total'] case final int count
                    when count > problems.length)
                  Text(
                    'Showing ${problems.length} of $count. Search to narrow the list.',
                  ),
                for (final item in problems)
                  ListTile(
                    title: Text(item['title'] as String),
                    subtitle: Text(
                      '${item['source_id']}${item['rating'] == null ? '' : ' · rating ${item['rating']}'}',
                    ),
                    trailing: IconButton(
                      icon: const Icon(Icons.playlist_add),
                      tooltip: 'Save to Sheets',
                      onPressed: saving.contains(item['source_id'])
                          ? null
                          : () => add(item),
                    ),
                  ),
              ],
            );
          },
        ),
      ],
    ),
  );
}
