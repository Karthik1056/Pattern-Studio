import 'dart:convert';
import 'dart:math';

import 'package:flutter/material.dart';

import 'analytics.dart';
import 'blind_practice.dart';
import 'daily.dart';
import 'paste.dart';
import 'practice_selection.dart';
import 'report_book.dart';
import 'reviews.dart';
import 'store.dart';
import 'studio.dart';

Future<void> _export(
  BuildContext context,
  String name,
  String mime,
  String text,
) async {
  try {
    await platform.invokeMethod<void>('export', {
      'name': name,
      'mime': mime,
      'text': text,
    });
  } catch (error) {
    if (context.mounted) notice(context, 'Export failed: $error');
  }
}

const _sections = [
  ('activity', Icons.calendar_view_week_outlined, 'Attempts by day'),
  ('strength', Icons.radar_outlined, 'Domains, patterns and sub-patterns'),
  ('recognition', Icons.timeline, 'Median time by week and practice mode'),
  ('confusion', Icons.grid_on, 'Actual and guessed patterns'),
  ('sheets', Icons.checklist_outlined, 'Sheets, sections and topics'),
  (
    'staleness',
    Icons.schedule_outlined,
    'Days since you last practiced each strong pattern',
  ),
  ('volume', Icons.bar_chart_outlined, 'New and resurfaced solves'),
  ('accuracy', Icons.fact_check_outlined, 'Correct Surprise and drill guesses'),
  ('relapse', Icons.refresh_outlined, 'Failed reviews after an unaided solve'),
  ('time', Icons.timer_outlined, 'Median solve time by difficulty'),
  ('habits', Icons.tune, 'Brute-first rate and hint dependence'),
  ('mistakes', Icons.rule, 'Mistake categories and examples'),
  ('coverage', Icons.account_tree_outlined, 'Solved sub-patterns by domain'),
];

class AnalyticsPage extends StatefulWidget {
  const AnalyticsPage({super.key, required this.book, required this.practice});
  final ReportBook book;
  final DailyPractice practice;

  @override
  State<AnalyticsPage> createState() => _AnalyticsPageState();
}

Widget _brutalIconChip(BuildContext context, IconData icon, String tone) {
  final borderInk = sketchBorderColor(context);
  final (bg, fg) = brutalToneColors(context, tone);
  return Container(
    width: 38,
    height: 38,
    decoration: BoxDecoration(
      color: bg,
      borderRadius: BorderRadius.circular(8),
      border: Border.all(color: borderInk, width: 1.5),
    ),
    child: Icon(icon, size: 20, color: fg),
  );
}

class _AnalyticsPageState extends State<AnalyticsPage> {
  late Analytics analytics = widget.book.analytics();

  @override
  Widget build(BuildContext context) {
    final cold = analytics.coldRecognition.rows.single;
    final muted = Theme.of(context).colorScheme.onSurfaceVariant;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Analytics'),
        actions: [
          IconButton(
            tooltip: 'Recompute analytics',
            icon: const Icon(Icons.refresh),
            onPressed: () =>
                setState(() => analytics = widget.book.analytics()),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 20, 24),
        children: [
          NeobrutalistBox(
            badge: 'Blind recognition',
            tone: 'teal',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${cold['correct']} of ${cold['eligible']} unseen medium problems '
                  'recognized correctly within two minutes',
                  style: Theme.of(
                    context,
                  ).textTheme.bodyMedium?.copyWith(height: 1.4),
                ),
                if (sampleWarning(cold) case final label?) ...[
                  const SizedBox(height: 6),
                  Text(label, style: TextStyle(color: muted)),
                ],
                if ((cold['missing_time'] as int) > 0) ...[
                  const SizedBox(height: 4),
                  Text(
                    '${cold['missing_time']} attempts without a recorded time',
                    style: TextStyle(color: muted),
                  ),
                ],
                const SizedBox(height: 12),
                Wrap(
                  spacing: 12,
                  runSpacing: 8,
                  children: [
                    FilledButton(
                      onPressed: () async {
                        await Navigator.push<void>(
                          context,
                          MaterialPageRoute(
                            builder: (_) => BlindPracticePage(
                              blind: BlindPractice(widget.practice),
                            ),
                          ),
                        );
                        if (mounted) {
                          setState(() => analytics = widget.book.analytics());
                        }
                      },
                      child: const Text('Blind practice'),
                    ),
                    OutlinedButton.icon(
                      onPressed: () => _export(
                        context,
                        'blind-recognition.csv',
                        'text/csv',
                        analytics.coldRecognition.csv(),
                      ),
                      icon: const Icon(Icons.download_outlined, size: 18),
                      label: const Text('CSV'),
                    ),
                  ],
                ),
              ],
            ),
          ),
          NeobrutalistBox(
            tone: 'blue',
            shadowOffset: 3,
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            onTap: () => Navigator.push<void>(
              context,
              MaterialPageRoute(builder: (_) => _ReportList(book: widget.book)),
            ),
            child: Row(
              children: [
                _brutalIconChip(context, Icons.description_outlined, 'blue'),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    'Weekly reports',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
                const Icon(Icons.chevron_right),
              ],
            ),
          ),
          for (final (key, icon, subtitle) in _sections)
            NeobrutalistBox(
              tone: 'neutral',
              shadowOffset: 3,
              margin: const EdgeInsets.only(bottom: 12),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              onTap: () => Navigator.push<void>(
                context,
                MaterialPageRoute(
                  builder: (_) => _AnalyticsDetail(
                    table: analytics.tables[key]!,
                    kind: key,
                    asOf: analytics.asOf,
                  ),
                ),
              ),
              child: Row(
                children: [
                  _brutalIconChip(context, icon, 'neutral'),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          analytics.tables[key]!.title,
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        const SizedBox(height: 2),
                        Text(
                          subtitle,
                          style: Theme.of(
                            context,
                          ).textTheme.bodySmall?.copyWith(color: muted),
                        ),
                      ],
                    ),
                  ),
                  const Icon(Icons.chevron_right),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _AnalyticsDetail extends StatefulWidget {
  const _AnalyticsDetail({
    required this.table,
    required this.kind,
    required this.asOf,
  });
  final AnalyticsTable table;
  final String kind;
  final String asOf;

  @override
  State<_AnalyticsDetail> createState() => _AnalyticsDetailState();
}

class _AnalyticsDetailState extends State<_AnalyticsDetail> {
  static const _pageSize = 20;
  String filter = '';
  int shown = _pageSize;
  String? selectedDay;
  String strengthScope = 'practiced'; // practiced | domain | pattern | subpattern | all
  final _sheetLimits = <String, int>{};

  @override
  Widget build(BuildContext context) {
    final kind = widget.kind;
    final table = widget.table;
    var rows = table.rows
        .where(
          (r) =>
              filter.isEmpty ||
              r.values.any((v) => v.toString().toLowerCase().contains(filter)),
        )
        .toList();
    if (kind == 'strength') {
      if (filter.isEmpty) {
        rows = switch (strengthScope) {
          'practiced' => rows.where((r) => r['strength'] != null).toList(),
          'domain' || 'pattern' || 'subpattern' =>
            rows.where((r) => r['level'] == strengthScope).toList(),
          _ => rows,
        };
      }
      rows.sort((a, b) {
        final first = a['strength'] as num?;
        final second = b['strength'] as num?;
        if (first == null && second == null) return 0;
        if (first == null) return 1;
        if (second == null) return -1;
        return second.compareTo(first);
      });
    }
    if (kind == 'recognition' && filter.isEmpty) {
      rows = rows.where((r) => r['node_id'] == '').toList().reversed.toList();
    }
    if (kind == 'activity' || kind == 'volume') rows = rows.reversed.toList();
    return Scaffold(
      appBar: AppBar(
        title: Text(table.title),
        actions: [
          if (kind == 'strength')
            IconButton(
              tooltip: 'Strength formula',
              icon: const Icon(Icons.info_outline),
              onPressed: () => showDialog<void>(
                context: context,
                builder: (dialog) => AlertDialog(
                  title: const Text('Strength formula'),
                  content: const Text(
                    'Over 90 days, each attempt’s weight halves every 30 days. '
                    'Strength is min(attempts ÷ 6, 1) × (35% unaided success + '
                    '25% confidence ÷ 5 + 25% recognition within 120 seconds) '
                    '+ 15% × exp(−days since last attempt ÷ 45). '
                    'Parent scores average practiced sub-patterns with weight 1 ÷ tier.',
                  ),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.pop(dialog),
                      child: const Text('Close'),
                    ),
                  ],
                ),
              ),
            ),
          IconButton(
            tooltip: 'Export CSV',
            icon: const Icon(Icons.download_outlined),
            onPressed: () =>
                _export(context, '$kind.csv', 'text/csv', table.csv()),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 20, 24),
        children: [
          if (kind == 'activity') ...[
            NeobrutalistBox(
              badge: 'Heatmap',
              tone: 'teal',
              child: _Heatmap(
                rows: table.rows,
                asOf: widget.asOf,
                selectedDay: selectedDay,
                onSelectDay: (day) => setState(
                  () => selectedDay = selectedDay == day ? null : day,
                ),
              ),
            ),
            if (selectedDay == null)
              const NeobrutalistBox(
                tone: 'neutral',
                shadowOffset: 3,
                child: Text('Tap a day on the heatmap to see its activity.'),
              )
            else if (table.rows.any((r) => r['day'] == selectedDay))
              for (final row in table.rows.where(
                (r) => r['day'] == selectedDay,
              ))
                _MetricTile(row: row, table: table, kind: kind)
            else
              NeobrutalistBox(
                badge: selectedDay!,
                tone: 'neutral',
                shadowOffset: 3,
                child: const Text('No activity logged on this day.'),
              ),
          ],
          if (kind == 'strength') ...[
            NeobrutalistBox(
              badge: 'Strength radar',
              tone: 'teal',
              child: _Radar(
                rows: table.rows.where((r) => r['level'] == 'domain').toList(),
              ),
            ),
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Wrap(
                spacing: 8,
                runSpacing: 6,
                children: [
                  for (final entry in const {
                    'practiced': 'Practiced',
                    'domain': 'Domains',
                    'pattern': 'Patterns',
                    'subpattern': 'Sub-patterns',
                    'all': 'All',
                  }.entries)
                    ChoiceChip(
                      label: Text(entry.value),
                      selected: strengthScope == entry.key,
                      onSelected: (_) => setState(() {
                        strengthScope = entry.key;
                        shown = _pageSize;
                      }),
                    ),
                ],
              ),
            ),
          ],
          if (kind == 'recognition')
            NeobrutalistBox(
              badge: 'Trend',
              tone: 'blue',
              child: _Trend(rows: rows, through: weekStart(widget.asOf)),
            ),
          if (kind == 'confusion' && rows.isNotEmpty)
            NeobrutalistBox(
              badge: 'Matrix',
              tone: 'alert',
              child: _Matrix(rows: rows),
            ),
          if (kind == 'sheets') ...[
            if (table.rows.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(bottom: 14),
                child: TextField(
                  decoration: const InputDecoration(
                    labelText: 'Filter sheets or sections',
                    prefixIcon: Icon(Icons.search),
                  ),
                  onChanged: (value) => setState(() {
                    filter = value.trim().toLowerCase();
                    _sheetLimits.clear();
                  }),
                ),
              ),
            _SheetProgressGroups(
              rows: table.rows,
              filter: filter,
              limits: _sheetLimits,
              pageSize: _pageSize,
              onShowMore: (sheetId) => setState(
                () => _sheetLimits[sheetId] =
                    (_sheetLimits[sheetId] ?? _pageSize) + _pageSize,
              ),
            ),
          ] else if (kind != 'activity') ...[
            if (table.rows.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(bottom: 14),
                child: TextField(
                  decoration: const InputDecoration(
                    labelText: 'Filter results',
                    prefixIcon: Icon(Icons.search),
                  ),
                  onChanged: (value) => setState(() {
                    filter = value.trim().toLowerCase();
                    shown = _pageSize;
                  }),
                ),
              ),
            if (rows.isEmpty)
              NeobrutalistBox(
                tone: 'neutral',
                shadowOffset: 3,
                child: Text(
                  kind == 'strength' &&
                          strengthScope == 'practiced' &&
                          filter.isEmpty
                      ? 'No practiced patterns yet. Switch to Domains or Sub-patterns to browse all.'
                      : 'No matching data.',
                ),
              ),
            if (kind == 'strength')
              for (final row in rows.take(shown)) _StrengthRow(row: row)
            else
              for (final row in rows.take(shown))
                _MetricTile(row: row, table: table, kind: kind),
            if (rows.length > shown)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: OutlinedButton(
                  onPressed: () => setState(() => shown += _pageSize),
                  child: Text('Show more (${rows.length - shown} remaining)'),
                ),
              ),
          ],
        ],
      ),
    );
  }
}

extension on List<Record> {
  List<Record> takeLast(int count) => skip(max(0, length - count)).toList();
}

String _formatValue(String key, Object value) {
  if (value is num &&
      (key == 'rate' || key == 'strength' || key.endsWith('_rate'))) {
    return '${(100 * value).toStringAsFixed(0)}%';
  }
  if (value is double) return value.toStringAsFixed(1);
  return value.toString();
}

class _StrengthRow extends StatelessWidget {
  const _StrengthRow({required this.row});
  final Record row;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final score = row['strength'] as num?;
    final pct = score == null ? null : (score * 100).round();
    final level = (row['level'] as String? ?? '').trim();
    final age = row['days_since_attempt'];
    final warning = sampleWarning(row);
    final meta = <String>[
      if (level.isNotEmpty) level,
      if (age != null) '${age}d ago',
      if (warning != null) warning,
      if (score == null) 'Not started',
    ].join(' · ');
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  row['name'] as String? ?? row['node_id'] as String? ?? '',
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              Text(
                pct == null ? '—' : '$pct%',
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                  color: pct == null ? scheme.onSurfaceVariant : scheme.secondary,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
          const SizedBox(height: 2),
          Text(
            meta,
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
              color: scheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 5),
          ClipRRect(
            borderRadius: BorderRadius.circular(999),
            child: LinearProgressIndicator(
              value: score == null ? 0 : score.toDouble().clamp(0, 1),
              minHeight: 5,
              backgroundColor: scheme.outlineVariant.withValues(alpha: 0.3),
            ),
          ),
        ],
      ),
    );
  }
}

class _SheetProgressGroups extends StatelessWidget {
  const _SheetProgressGroups({
    required this.rows,
    required this.filter,
    required this.limits,
    required this.pageSize,
    required this.onShowMore,
  });

  final List<Record> rows;
  final String filter;
  final Map<String, int> limits;
  final int pageSize;
  final ValueChanged<String> onShowMore;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final summaries = <String, Record>{};
    final childrenBySheet = <String, List<Record>>{};
    for (final row in rows) {
      final sheetId = row['sheet_id'] as String;
      final section = row['section'] as String? ?? '';
      final topic = row['topic'] as String? ?? '';
      if (section.isEmpty && topic.isEmpty) {
        summaries[sheetId] = row;
      } else {
        final matches =
            filter.isEmpty ||
            '${row['name']} $section $topic'.toLowerCase().contains(filter);
        if (matches) {
          childrenBySheet.putIfAbsent(sheetId, () => []).add(row);
        }
      }
    }
    final sheetIds = <String>[
      for (final id in summaries.keys)
        if (filter.isEmpty ||
            (summaries[id]!['name'] as String)
                .toLowerCase()
                .contains(filter) ||
            (childrenBySheet[id]?.isNotEmpty ?? false))
          id,
      for (final id in childrenBySheet.keys)
        if (!summaries.containsKey(id)) id,
    ];
    if (sheetIds.isEmpty) {
      return const NeobrutalistBox(
        tone: 'neutral',
        shadowOffset: 3,
        child: Text('No matching sheets.'),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final sheetId in sheetIds)
          (() {
            final summary = summaries[sheetId];
            final children = childrenBySheet[sheetId] ?? const <Record>[];
            final name =
                (summary?['name'] ?? children.firstOrNull?['name'] ?? sheetId)
                    as String;
            final solved = (summary?['solved'] as num?)?.toInt() ?? 0;
            final total = (summary?['total'] as num?)?.toInt() ?? 0;
            final ratio = total == 0 ? 0.0 : solved / total;
            final pct = (ratio * 100).round();
            final limit = limits[sheetId] ?? pageSize;
            final shown = children.length < limit ? children.length : limit;
            final remaining = children.length - shown;
            return NeobrutalistBox(
              tone: 'blue',
              shadowOffset: 3,
              margin: const EdgeInsets.only(bottom: 12),
              padding: EdgeInsets.zero,
              child: Theme(
                data: Theme.of(
                  context,
                ).copyWith(dividerColor: Colors.transparent),
                child: ExpansionTile(
                  key: PageStorageKey('sheet-progress-$sheetId'),
                  initiallyExpanded: filter.isNotEmpty,
                  title: Row(
                    children: [
                      Expanded(child: Text(name)),
                      Text(
                        '$pct%',
                        style: Theme.of(context).textTheme.labelLarge?.copyWith(
                          color: scheme.secondary,
                          fontWeight: FontWeight.w700,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ],
                  ),
                  subtitle: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '$solved / $total solved · ${children.length} sections',
                        style: const TextStyle(
                          fontFeatures: [FontFeature.tabularFigures()],
                        ),
                      ),
                      const SizedBox(height: 5),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(999),
                        child: LinearProgressIndicator(
                          value: ratio,
                          minHeight: 5,
                          backgroundColor: scheme.outlineVariant.withValues(
                            alpha: 0.35,
                          ),
                        ),
                      ),
                    ],
                  ),
                  children: [
                    for (var i = 0; i < shown; i++)
                      (() {
                        final row = children[i];
                        final section = row['section'] as String? ?? '';
                        final topic = row['topic'] as String? ?? '';
                        final label = topic.isEmpty ? section : '$section · $topic';
                        final s = (row['solved'] as num?)?.toInt() ?? 0;
                        final t = (row['total'] as num?)?.toInt() ?? 0;
                        final r = t == 0 ? 0.0 : s / t;
                        return Padding(
                          padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      label,
                                      style: Theme.of(
                                        context,
                                      ).textTheme.bodyMedium,
                                    ),
                                  ),
                                  Text(
                                    '$s / $t',
                                    style: Theme.of(context)
                                        .textTheme
                                        .labelMedium
                                        ?.copyWith(
                                          fontFeatures: const [
                                            FontFeature.tabularFigures(),
                                          ],
                                        ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 4),
                              ClipRRect(
                                borderRadius: BorderRadius.circular(999),
                                child: LinearProgressIndicator(
                                  value: r,
                                  minHeight: 4,
                                  backgroundColor: scheme.outlineVariant
                                      .withValues(alpha: 0.3),
                                ),
                              ),
                            ],
                          ),
                        );
                      })(),
                    if (remaining > 0)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                        child: OutlinedButton(
                          onPressed: () => onShowMore(sheetId),
                          child: Text('Show more ($remaining remaining)'),
                        ),
                      ),
                  ],
                ),
              ),
            );
          })(),
      ],
    );
  }
}

class _MetricTile extends StatelessWidget {
  const _MetricTile({
    required this.row,
    required this.table,
    required this.kind,
  });
  final Record row;
  final AnalyticsTable table;
  final String kind;

  @override
  Widget build(BuildContext context) {
    final title =
        row['name'] ??
        row['actual'] ??
        row['week'] ??
        row['day'] ??
        table.title;
    final fields = [
      for (final entry in table.columns.entries)
        if (![
              'node_id',
              'name',
              'actual_id',
              'actual',
              'guessed_id',
              'sheet_id',
            ].contains(entry.key) &&
            row[entry.key] != title &&
            row[entry.key] != '' &&
            row[entry.key] != null)
          '${entry.value} · ${_formatValue(entry.key, row[entry.key])}',
      if (kind == 'strength' && row['strength'] == null) 'Not started',
      if (sampleWarning(row) case final text?) text,
    ];
    final tone = switch (kind) {
      'mistakes' || 'relapse' || 'confusion' => 'alert',
      'recognition' || 'time' || 'sheets' => 'blue',
      'activity' || 'strength' || 'coverage' => 'teal',
      _ => 'neutral',
    };
    return NeobrutalistBox(
      badge: title.toString(),
      tone: tone,
      shadowOffset: 3,
      margin: const EdgeInsets.only(bottom: 12),
      child: fields.isEmpty
          ? const SizedBox.shrink()
          : SelectableText(
              fields.join('\n'),
              style: Theme.of(
                context,
              ).textTheme.bodyMedium?.copyWith(height: 1.45),
            ),
    );
  }
}

class _Heatmap extends StatefulWidget {
  const _Heatmap({
    required this.rows,
    required this.asOf,
    this.selectedDay,
    this.onSelectDay,
  });
  final List<Record> rows;
  final String asOf;
  final String? selectedDay;
  final ValueChanged<String>? onSelectDay;

  @override
  State<_Heatmap> createState() => _HeatmapState();
}

class _HeatmapState extends State<_Heatmap> {
  static const _months = [
    'January',
    'February',
    'March',
    'April',
    'May',
    'June',
    'July',
    'August',
    'September',
    'October',
    'November',
    'December',
  ];
  static const _weekdays = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];

  late int year;
  late int month;

  @override
  void initState() {
    super.initState();
    final seed =
        DateTime.tryParse(widget.selectedDay ?? '') ??
        DateTime.tryParse(widget.asOf) ??
        DateTime.now();
    year = seed.year;
    month = seed.month;
  }

  void _shiftMonth(int delta) {
    final next = DateTime.utc(year, month + delta, 1);
    setState(() {
      year = next.year;
      month = next.month;
    });
  }

  void _shiftYear(int delta) => setState(() => year += delta);

  Future<void> _pickMonthYear() async {
    var pickedYear = year;
    final picked = await showDialog<(int, int)>(
      context: context,
      builder: (dialog) => StatefulBuilder(
        builder: (dialog, change) => AlertDialog(
          title: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              IconButton(
                tooltip: 'Previous year',
                icon: const Icon(Icons.chevron_left),
                onPressed: () => change(() => pickedYear--),
              ),
              Text(
                '$pickedYear',
                style: const TextStyle(
                  fontFeatures: [FontFeature.tabularFigures()],
                ),
              ),
              IconButton(
                tooltip: 'Next year',
                icon: const Icon(Icons.chevron_right),
                onPressed: () => change(() => pickedYear++),
              ),
            ],
          ),
          content: Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (var m = 1; m <= 12; m++)
                ChoiceChip(
                  label: Text(_months[m - 1].substring(0, 3)),
                  selected: pickedYear == year && m == month,
                  onSelected: (_) => Navigator.pop(dialog, (pickedYear, m)),
                ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialog),
              child: const Text('Cancel'),
            ),
          ],
        ),
      ),
    );
    if (picked != null && mounted) {
      setState(() {
        year = picked.$1;
        month = picked.$2;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme;
    final byDay = <String, Record>{
      for (final row in widget.rows) row['day'] as String: row,
    };
    final first = DateTime.utc(year, month, 1);
    final daysInMonth = DateTime.utc(year, month + 1, 0).day;
    final leadingEmpty = first.weekday - 1; // Monday = 0
    final totalCells = leadingEmpty + daysInMonth;
    final weeks = (totalCells / 7).ceil();

    var monthAttempts = 0;
    var activeDays = 0;
    for (var day = 1; day <= daysInMonth; day++) {
      final key =
          '${year.toString().padLeft(4, '0')}-${month.toString().padLeft(2, '0')}-${day.toString().padLeft(2, '0')}';
      final count = (byDay[key]?['attempts'] as num?)?.toInt() ?? 0;
      monthAttempts += count;
      if (count > 0) activeDays++;
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            IconButton(
              tooltip: 'Previous year',
              visualDensity: VisualDensity.compact,
              icon: const Icon(Icons.keyboard_double_arrow_left, size: 20),
              onPressed: () => _shiftYear(-1),
            ),
            IconButton(
              tooltip: 'Previous month',
              visualDensity: VisualDensity.compact,
              icon: const Icon(Icons.chevron_left, size: 22),
              onPressed: () => _shiftMonth(-1),
            ),
            Expanded(
              child: InkWell(
                borderRadius: BorderRadius.circular(8),
                onTap: _pickMonthYear,
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Text(
                    '${_months[month - 1]} $year',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
              ),
            ),
            IconButton(
              tooltip: 'Next month',
              visualDensity: VisualDensity.compact,
              icon: const Icon(Icons.chevron_right, size: 22),
              onPressed: () => _shiftMonth(1),
            ),
            IconButton(
              tooltip: 'Next year',
              visualDensity: VisualDensity.compact,
              icon: const Icon(Icons.keyboard_double_arrow_right, size: 20),
              onPressed: () => _shiftYear(1),
            ),
          ],
        ),
        Text(
          '$monthAttempts ${monthAttempts == 1 ? 'attempt' : 'attempts'} · $activeDays active ${activeDays == 1 ? 'day' : 'days'}',
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.labelSmall?.copyWith(
            color: color.onSurfaceVariant,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            for (final label in _weekdays)
              Expanded(
                child: Text(
                  label,
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    color: color.onSurfaceVariant,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 6),
        for (var week = 0; week < weeks; week++)
          Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: Row(
              children: [
                for (var col = 0; col < 7; col++)
                  Expanded(
                    child: (() {
                      final dayNum = week * 7 + col - leadingEmpty + 1;
                      if (dayNum < 1 || dayNum > daysInMonth) {
                        return const SizedBox(height: 36);
                      }
                      final key =
                          '${year.toString().padLeft(4, '0')}-${month.toString().padLeft(2, '0')}-${dayNum.toString().padLeft(2, '0')}';
                      final attempts =
                          (byDay[key]?['attempts'] as num?)?.toInt() ?? 0;
                      final ratio = min(1.0, attempts / 5);
                      final selected = key == widget.selectedDay;
                      return Tooltip(
                        message: '$key · $attempts attempts',
                        child: GestureDetector(
                          key: ValueKey('heatmap-$key'),
                          behavior: HitTestBehavior.opaque,
                          onTap: () => widget.onSelectDay?.call(key),
                          child: Container(
                            height: 36,
                            margin: const EdgeInsets.symmetric(horizontal: 2),
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(6),
                              border: selected
                                  ? Border.all(
                                      color: color.secondary,
                                      width: 2.5,
                                    )
                                  : null,
                              color: Color.lerp(
                                color.surfaceContainerHighest,
                                color.primary,
                                ratio,
                              ),
                            ),
                            child: Text(
                              '$dayNum',
                              style: Theme.of(context).textTheme.labelMedium
                                  ?.copyWith(
                                    color: ratio >= 0.55
                                        ? color.onPrimary
                                        : color.onSurface,
                                    fontWeight: attempts > 0 || selected
                                        ? FontWeight.w700
                                        : FontWeight.w400,
                                    fontFeatures: const [
                                      FontFeature.tabularFigures(),
                                    ],
                                  ),
                            ),
                          ),
                        ),
                      );
                    })(),
                  ),
              ],
            ),
          ),
        const SizedBox(height: 6),
        Text(
          'Tap the month to jump year. Tap a day to view details.',
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.labelSmall?.copyWith(
            color: color.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}

class _Radar extends StatelessWidget {
  const _Radar({required this.rows});
  final List<Record> rows;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final practiced = rows.where((r) => r['strength'] != null).toList();
    if (practiced.isEmpty)
      return const Text('Log a practice attempt to see your pattern strength.');
    return Column(
      children: [
        SizedBox(
          width: 250,
          height: 210,
          child: CustomPaint(
            painter: _RadarPainter(rows, colors.primary, colors.outlineVariant),
          ),
        ),
        for (final (index, row) in rows.indexed)
          ListTile(
            dense: true,
            leading: Text('${index + 1}'),
            title: Text(row['name'] as String),
            subtitle: row['strength'] == null
                ? null
                : Text(
                    sampleWarning(row) ?? '${row['samples']} recent attempts',
                  ),
            trailing: Text(
              row['strength'] == null
                  ? 'Not started'
                  : _formatValue('strength', row['strength']),
            ),
          ),
      ],
    );
  }
}

class _RadarPainter extends CustomPainter {
  const _RadarPainter(this.rows, this.ink, this.grid);
  final List<Record> rows;
  final Color ink;
  final Color grid;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final radius = min(size.width, size.height) / 2 - 24;
    Offset point(int i, double fraction) {
      final angle = -pi / 2 + 2 * pi * i / rows.length;
      return center + Offset(cos(angle), sin(angle)) * (radius * fraction);
    }

    final gridPaint = Paint()
      ..color = grid
      ..style = PaintingStyle.stroke;
    final fill = Paint()..color = ink;
    final edge = Paint()
      ..color = ink
      ..strokeWidth = 2;
    for (var level = 1; level <= 4; level++) {
      final path = Path()
        ..moveTo(point(0, level / 4).dx, point(0, level / 4).dy);
      for (var i = 1; i < rows.length; i++) {
        final p = point(i, level / 4);
        path.lineTo(p.dx, p.dy);
      }
      canvas.drawPath(path..close(), gridPaint);
    }
    for (var i = 0; i < rows.length; i++) {
      canvas.drawLine(center, point(i, 1), gridPaint);
      final label = TextPainter(
        text: TextSpan(
          text: '${i + 1}',
          style: TextStyle(color: ink, fontSize: 12),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      label.paint(
        canvas,
        point(i, 1.24) - Offset(label.width / 2, label.height / 2),
      );
      final score = rows[i]['strength'] as double?;
      if (score == null) continue;
      final next = (i + 1) % rows.length;
      final nextScore = rows[next]['strength'] as double?;
      if (nextScore != null)
        canvas.drawLine(point(i, score), point(next, nextScore), edge);
      canvas.drawCircle(point(i, score), 4, fill);
    }
  }

  @override
  bool shouldRepaint(_RadarPainter old) =>
      old.rows != rows || old.ink != ink || old.grid != grid;
}

class _Trend extends StatelessWidget {
  const _Trend({required this.rows, required this.through});
  final List<Record> rows;
  final String through;

  @override
  Widget build(BuildContext context) {
    // A search can match several patterns. Keep the series on a single node.
    final node = rows.firstOrNull?['node_id'];
    final weeks = [for (var i = 7; i >= 0; i--) shiftDay(through, -7 * i)];
    final points = rows
        .where((r) => r['node_id'] == node && weeks.contains(r['week']))
        .toList();
    if (points.isEmpty) return const SizedBox.shrink();
    final scheme = Theme.of(context).colorScheme;
    final inks = {
      'Blind': scheme.primary,
      'Resurface': scheme.tertiary,
      'Guided': scheme.secondary,
      'Unspecified': scheme.onSurfaceVariant,
    };
    final scale = points.fold<double>(
      120,
      (maxValue, r) => max(maxValue, (r['median_seconds'] as num).toDouble()),
    );
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('${points.first['name']} · last eight weeks · median seconds'),
          Text('0–${scale.ceil()} seconds'),
          SizedBox(
            height: 125,
            width: double.infinity,
            child: CustomPaint(
              painter: _TrendPainter(
                points,
                weeks,
                inks,
                scale,
                scheme.outlineVariant,
              ),
            ),
          ),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [Text(weeks.first), Text(weeks.last)],
          ),
          Wrap(
            spacing: 12,
            children: [
              for (final ink in inks.entries.where(
                (ink) => points.any((r) => r['mode'] == ink.key),
              ))
                Text(ink.key, style: TextStyle(color: ink.value)),
            ],
          ),
        ],
      ),
    );
  }
}

class _TrendPainter extends CustomPainter {
  const _TrendPainter(this.rows, this.weeks, this.inks, this.scale, this.grid);
  final List<Record> rows;
  final List<String> weeks;
  final Map<String, Color> inks;
  final double scale;
  final Color grid;

  @override
  void paint(Canvas canvas, Size size) {
    final width = size.width - 16, height = size.height - 16;
    final axis = Paint()..color = grid;
    for (final second in {0.0, min(120.0, scale), scale}) {
      final y = 8 + (1 - second / scale) * height;
      canvas.drawLine(Offset(8, y), Offset(width + 8, y), axis);
    }
    for (final entry in inks.entries) {
      final brush = Paint()
        ..color = entry.value
        ..strokeWidth = 2;
      Offset? previous;
      for (final (i, week) in weeks.indexed) {
        final row = rows
            .where((r) => r['week'] == week && r['mode'] == entry.key)
            .firstOrNull;
        if (row == null) {
          previous = null;
          continue;
        }
        final point = Offset(
          8 + width * i / (weeks.length - 1),
          8 + (1 - (row['median_seconds'] as num) / scale) * height,
        );
        if (previous != null) canvas.drawLine(previous, point, brush);
        canvas.drawCircle(point, 4, brush);
        previous = point;
      }
    }
  }

  @override
  bool shouldRepaint(_TrendPainter old) =>
      old.rows != rows || old.inks != inks || old.scale != scale;
}

class _Matrix extends StatelessWidget {
  const _Matrix({required this.rows});
  final List<Record> rows;

  @override
  Widget build(BuildContext context) {
    final ranked = rows.toList()
      ..sort((a, b) => (b['count'] as int).compareTo(a['count'] as int));
    final actual = ranked.map((r) => r['actual_id'] as String).toSet().take(8);
    final guessed = ranked
        .map((r) => r['guessed_id'] as String)
        .toSet()
        .take(8);
    final cells = {
      for (final row in rows) (row['actual_id'], row['guessed_id']): row,
    };
    final colors = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('Actual pattern ↓   Guessed pattern →'),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: DataTable(
            columnSpacing: 16,
            columns: [
              const DataColumn(label: Text('Actual')),
              for (final id in guessed) DataColumn(label: Text(id)),
            ],
            rows: [
              for (final id in actual)
                DataRow(
                  cells: [
                    DataCell(Text(id)),
                    for (final other in guessed)
                      DataCell(
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          color: cells[(id, other)] == null
                              ? null
                              : colors.primaryContainer,
                          child: Text('${cells[(id, other)]?['count'] ?? 0}'),
                        ),
                      ),
                  ],
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _ReportList extends StatefulWidget {
  const _ReportList({required this.book});
  final ReportBook book;

  @override
  State<_ReportList> createState() => _ReportListState();
}

class _ReportListState extends State<_ReportList> {
  late Future<void> loading = widget.book.ensureLatest();

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Weekly reports')),
    body: FutureBuilder(
      future: loading,
      builder: (context, snapshot) => ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 20, 24),
        children: [
          if (snapshot.connectionState != ConnectionState.done)
            const Padding(
              padding: EdgeInsets.only(bottom: 12),
              child: LinearProgressIndicator(),
            ),
          if (snapshot.hasError)
            NeobrutalistBox(
              badge: 'Sync issue',
              tone: 'alert',
              shadowOffset: 3,
              onTap: () => setState(() => loading = widget.book.ensureLatest()),
              child: const Row(
                children: [
                  Expanded(child: Text('Could not save the latest report')),
                  Icon(Icons.refresh),
                ],
              ),
            ),
          for (final report in widget.book.reports)
            NeobrutalistBox(
              badge: 'Sunday',
              tone: 'blue',
              shadowOffset: 3,
              margin: const EdgeInsets.only(bottom: 12),
              onTap: () => Navigator.push<void>(
                context,
                MaterialPageRoute(
                  builder: (_) =>
                      _ReportPage(book: widget.book, original: report),
                ),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${report['data']['period_start']} to ${report['data']['period_end']}',
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${report['id']}',
                          style: Theme.of(context).textTheme.bodySmall
                              ?.copyWith(
                                color: Theme.of(
                                  context,
                                ).colorScheme.onSurfaceVariant,
                              ),
                        ),
                      ],
                    ),
                  ),
                  const Icon(Icons.chevron_right),
                ],
              ),
            ),
        ],
      ),
    ),
  );
}

class _ReportPage extends StatefulWidget {
  const _ReportPage({required this.book, required this.original});
  final ReportBook book;
  final Record original;

  @override
  State<_ReportPage> createState() => _ReportPageState();
}

String _unescapeMd(String line) =>
    line.replaceAllMapped(RegExp(r'\\([\\`*_\[\]<>])'), (m) => m[1]!);

String _reportSectionTone(String title) {
  final lower = title.toLowerCase();
  if (lower.contains('slipped') ||
      lower.contains('mistake') ||
      lower.contains('confusable')) {
    return 'alert';
  }
  if (lower.contains('summary') ||
      lower.contains('improved') ||
      lower.contains('focus')) {
    return 'teal';
  }
  if (lower.contains('recognition') ||
      lower.contains('revision') ||
      lower.contains('review') ||
      lower.contains('sheet')) {
    return 'blue';
  }
  return 'neutral';
}

({String? title, List<(String, List<String>)> sections}) _parseReportMarkdown(
  String markdown,
) {
  String? reportTitle;
  final sections = <(String, List<String>)>[];
  String? currentTitle;
  var currentLines = <String>[];

  void flush() {
    if (currentTitle != null) {
      sections.add((currentTitle, currentLines));
    }
    currentLines = <String>[];
  }

  for (final raw in markdown.split('\n')) {
    final line = raw.trim();
    if (line.startsWith('# ')) {
      reportTitle = _unescapeMd(line.substring(2).trim());
    } else if (line.startsWith('## ')) {
      flush();
      currentTitle = _unescapeMd(line.substring(3).trim());
    } else if (line.isNotEmpty) {
      final cleaned = line.startsWith('- ')
          ? '• ${_unescapeMd(line.substring(2))}'
          : _unescapeMd(line);
      currentLines.add(cleaned);
    }
  }
  flush();
  return (title: reportTitle, sections: sections);
}

class _ReportPageState extends State<_ReportPage> {
  Record? recomputed;

  @override
  Widget build(BuildContext context) {
    final report = recomputed ?? widget.original;
    final data = report['data'] as Record;
    final id = report['id'] as String;
    final markdown = report['markdown'] as String;
    final parsed = _parseReportMarkdown(markdown);
    return Scaffold(
      appBar: AppBar(
        title: Text(recomputed == null ? 'Weekly report' : 'Recomputed report'),
        actions: [
          PopupMenuButton<String>(
            tooltip: 'Report actions',
            onSelected: (action) {
              switch (action) {
                case 'recompute':
                  setState(
                    () => recomputed = widget.book.recompute(id).toRecord(),
                  );
                case 'show_saved':
                  setState(() => recomputed = null);
                case 'json':
                  _export(
                    context,
                    'weekly-report-$id.json',
                    'application/json',
                    const JsonEncoder.withIndent('  ').convert(data),
                  );
                case 'markdown':
                  _export(
                    context,
                    'weekly-report-$id.md',
                    'text/markdown',
                    markdown,
                  );
              }
            },
            itemBuilder: (_) => [
              const PopupMenuItem(value: 'json', child: Text('Export JSON')),
              const PopupMenuItem(
                value: 'markdown',
                child: Text('Export Markdown'),
              ),
              const PopupMenuItem(
                value: 'recompute',
                child: Text('Recompute from current records'),
              ),
              if (recomputed != null)
                const PopupMenuItem(
                  value: 'show_saved',
                  child: Text('Show saved report'),
                ),
            ],
          ),
        ],
      ),
      body: SelectionArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 20, 24),
          children: [
            if (parsed.title case final title?)
              NeobrutalistBox(
                tone: 'neutral',
                shadowOffset: 3,
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 12,
                ),
                child: Text(
                  title,
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
              ),
            for (final (sectionTitle, lines) in parsed.sections)
              NeobrutalistBox(
                badge: sectionTitle,
                tone: _reportSectionTone(sectionTitle),
                child: lines.isEmpty
                    ? const Text('No entries.')
                    : Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          for (var i = 0; i < lines.length; i++) ...[
                            Text(
                              lines[i],
                              style: Theme.of(
                                context,
                              ).textTheme.bodyMedium?.copyWith(height: 1.45),
                            ),
                            if (i < lines.length - 1) const SizedBox(height: 6),
                          ],
                        ],
                      ),
              ),
          ],
        ),
      ),
    );
  }
}
