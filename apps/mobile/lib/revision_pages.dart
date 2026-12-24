import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'daily.dart';
import 'paste.dart';
import 'reviews.dart';
import 'store.dart';
import 'studio.dart';
import 'weekly_revision.dart';

class DueReviewsPage extends StatefulWidget {
  const DueReviewsPage({super.key, required this.practice});

  final DailyPractice practice;

  @override
  State<DueReviewsPage> createState() => _DueReviewsPageState();
}

class _DueReviewsPageState extends State<DueReviewsPage> {
  @override
  Widget build(BuildContext context) {
    final practice = widget.practice;
    final seen = <String>{};
    final due = practice
        .reviewsDue()
        .where((r) => seen.add(r.latest['id'] as String))
        .toList();
    return Scaffold(
      appBar: AppBar(title: const Text('Due today')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 20, 24),
        children: [
          if (due.isEmpty)
            const NeobrutalistBox(
              badge: 'All clear',
              tone: 'teal',
              shadowOffset: 3,
              child: Text('You’re caught up on reviews.'),
            ),
          for (final entry in due)
            NeobrutalistBox(
              tone: 'neutral',
              shadowOffset: 3,
              margin: const EdgeInsets.only(bottom: 12),
              padding: EdgeInsets.zero,
              child: ListTile(
                title: Text(entry.problem['title'] as String),
                subtitle: Text(
                  entry.dueOn == practice.today
                      ? 'Due today'
                      : 'Due ${_formatDate(context, entry.dueOn)}',
                ),
                trailing: const Icon(Icons.chevron_right),
                onTap: () async {
                  await Navigator.push<void>(
                    context,
                    MaterialPageRoute(
                      builder: (_) => ProblemPage(
                        store: practice.store,
                        problem: entry.problem,
                        practice: PracticeLog(
                          context: 'review',
                          suggested: entry.latest['subpattern_id'] as String,
                        ),
                      ),
                    ),
                  );
                  if (mounted) setState(() {});
                },
              ),
            ),
        ],
      ),
    );
  }
}

String _formatDate(BuildContext context, String day) =>
    MaterialLocalizations.of(context).formatMediumDate(DateTime.parse(day));

class WeeklyRevisionPage extends StatefulWidget {
  const WeeklyRevisionPage({super.key, required this.revision});

  final WeeklyRevision revision;

  @override
  State<WeeklyRevisionPage> createState() => _WeeklyRevisionPageState();
}

class _WeeklyRevisionPageState extends State<WeeklyRevisionPage> {
  WeeklyRevision get revision => widget.revision;
  DailyPractice get practice => revision.practice;
  Store get store => practice.store;
  late Future<Record?> loading = revision.openWeek();

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Weekly revision')),
    body: FutureBuilder(
      future: loading,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snapshot.hasError) {
          return Center(
            child: FilledButton(
              onPressed: () => setState(() => loading = revision.openWeek()),
              child: const Text('Retry opening revision'),
            ),
          );
        }
        final sessions = revision.sessions;
        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 20, 24),
          children: [
            if (sessions.isEmpty)
              NeobrutalistBox(
                badge: 'Upcoming',
                tone: 'blue',
                shadowOffset: 3,
                child: Text(
                  'Your next revision opens on ${revision.weekdayName}.',
                ),
              ),
            for (final session in sessions)
              NeobrutalistBox(
                tone: 'neutral',
                shadowOffset: 3,
                margin: const EdgeInsets.only(bottom: 12),
                padding: EdgeInsets.zero,
                child: ListTile(
                  leading: const Icon(Icons.event_repeat_outlined),
                  title: Text(
                    _formatDate(context, session['scheduled_day'] as String),
                  ),
                  subtitle: Text(_status(session)),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () async {
                    await Navigator.push<void>(
                      context,
                      MaterialPageRoute(
                        builder: (_) => _RevisionSession(
                          revision: revision,
                          id: session['id'] as String,
                        ),
                      ),
                    );
                    if (mounted) setState(() {});
                  },
                ),
              ),
          ],
        );
      },
    ),
  );

  String _status(Record session) {
    final id = session['id'] as String;
    final completed = store.revisionAttempts(id).length;
    final count = (session['items'] as List).length;
    final status = completed == count
        ? 'Complete'
        : !store.revisionOpen(session, practice.today)
        ? 'Closed'
        : id == weekStart(practice.today)
        ? 'This week'
        : 'Carried over';
    return '$status · $completed of $count logged';
  }
}

class _RevisionSession extends StatefulWidget {
  const _RevisionSession({required this.revision, required this.id});

  final WeeklyRevision revision;
  final String id;

  @override
  State<_RevisionSession> createState() => _RevisionSessionState();
}

class _RevisionSessionState extends State<_RevisionSession> {
  WeeklyRevision get revision => widget.revision;
  DailyPractice get practice => revision.practice;
  Store get store => practice.store;

  Future<void> _copy(List<String> nodes) async {
    await Clipboard.setData(ClipboardData(text: revision.prompt(nodes)));
    if (mounted) notice(context, 'Revision prompt copied');
  }

  Future<void> _import(String node) async {
    final raw = await askForText(
      context,
      'Paste a fresh problem',
      'Title followed by the full statement',
      '',
      preserveWhitespace: true,
    );
    if (raw == null || !mounted) return;
    try {
      await revision.importFresh(widget.id, node, raw);
      if (mounted) setState(() {});
    } catch (error) {
      if (mounted) notice(context, error.toString());
    }
  }

  @override
  Widget build(BuildContext context) {
    final session = store.get('revisions', widget.id)!;
    final targets = (session['items'] as List).cast<Record>();
    final attempts = {
      for (final a in store.revisionAttempts(widget.id)) a['revision_node']: a,
    };
    final open = store.revisionOpen(session, practice.today);
    final unaided = attempts.values.where(solvedUnaided).length;
    final hints = attempts.values
        .where(
          (a) =>
              a['result'] == 'solved_with_hints' ||
              (a['hints'] as int? ?? 0) > 0,
        )
        .length;
    final slipped = targets
        .where((target) {
          final attempt = attempts[target['node_id']];
          return attempt != null && !solvedUnaided(attempt);
        })
        .map((target) => practice.nodeName(target['node_id'] as String))
        .toList();
    final fresh = targets
        .where((target) => target['problem_id'] == null)
        .map((target) => target['node_id'] as String)
        .toList();
    return Scaffold(
      appBar: AppBar(
        title: Text(_formatDate(context, session['scheduled_day'] as String)),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(
            '${attempts.length} of ${targets.length} logged',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          if (attempts.isNotEmpty) ...[
            Text('$unaided solved unaided · $hints used hints'),
            if (slipped.isNotEmpty)
              Text('Practice again · ${slipped.join(', ')}'),
          ],
          if (open && fresh.length > 1)
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: () => _copy(fresh),
                icon: const Icon(Icons.copy_outlined),
                label: const Text('Copy prompt for fresh targets'),
              ),
            ),
          for (final target in targets)
            _targetCard(target, attempts[target['node_id']], open),
        ],
      ),
    );
  }

  Widget _targetCard(Record target, Record? attempt, bool open) {
    final node = target['node_id'] as String;
    final id = target['problem_id'] as String?;
    final problem = id == null ? null : store.get('problems', id);
    final fresh = target['mode'] == 'fresh';
    final outcome = (attempt?['result'] as String?)?.replaceAll('_', ' ');
    return NeobrutalistBox(
      badge: practice.nodeName(node),
      tone: fresh ? 'blue' : 'teal',
      shadowOffset: 3,
      margin: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            [
              fresh ? 'Fresh' : 'Resurface',
              ?problem?['title'],
              ?outcome,
            ].join(' · '),
          ),
            if (open && attempt == null)
              if (problem == null)
                Wrap(
                  children: [
                    TextButton(
                      onPressed: () => _copy([node]),
                      child: const Text('Copy prompt'),
                    ),
                    TextButton(
                      onPressed: () => _import(node),
                      child: const Text('Paste problem'),
                    ),
                  ],
                )
              else
                TextButton(
                  onPressed: () async {
                    await Navigator.push<void>(
                      context,
                      MaterialPageRoute(
                        builder: (_) => ProblemPage(
                          store: store,
                          problem: problem,
                          practice: PracticeLog(
                            context: fresh
                                ? 'revision_fresh'
                                : 'revision_resurface',
                            revisionId: widget.id,
                            revisionNode: node,
                            suggested: node,
                          ),
                        ),
                      ),
                    );
                    if (mounted) setState(() {});
                  },
                  child: const Text('Open problem'),
                ),
        ],
      ),
    );
  }
}
