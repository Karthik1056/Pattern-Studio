import 'dart:math';

import 'package:flutter/material.dart';

import 'daily.dart';
import 'logger.dart';
import 'paste.dart';
import 'practice_selection.dart';
import 'reviews.dart';
import 'sheet_data.dart';
import 'store.dart';
import 'studio.dart';

class BlindPractice {
  const BlindPractice(this.practice);
  final DailyPractice practice;
  Store get store => practice.store;

  Record? get pending {
    final logged = store.entries('attempts').map((a) => a['blind_id']).toSet();
    return store
        .entries('blind_sessions')
        .where((s) => s['skipped'] != true && !logged.contains(s['id']))
        .firstOrNull;
  }

  Future<Record?> open() => store.write(() async {
    if (pending case final session?) return session;
    final exposed = <String>{};
    void mark(Object? id) {
      if (id is! String) return;
      exposed.add('id:$id');
      final problem = store.get('problems', id);
      if (problem != null) exposed.addAll(problemKeys(problem));
    }

    for (final bucket in [
      'attempts',
      'blind_sessions',
      'surprise_events',
      'problem_exposures',
    ]) {
      for (final row in store.entries(bucket)) {
        mark(row['problem_id']);
      }
    }
    for (final drill in store.entries('recognition_drills')) {
      for (final option in (drill['choices'] as List).cast<Record>()) {
        mark(option['problem_id']);
      }
    }
    for (final card in store.entries('daily_cards')) {
      for (final item in (card['items'] as Record).values.cast<Record>()) {
        if (item['started_at'] != null) mark(item['problem_id']);
      }
    }
    final candidates =
        store
            .entries('problems')
            .where(
              (p) =>
                  p['target_subpattern_id'] == null &&
                  hasProblemStatement(p) &&
                  !exposed.contains('id:${p['id']}') &&
                  !problemKeys(p).any(exposed.contains),
            )
            .toList()
          ..sort((a, b) => (a['id'] as String).compareTo(b['id'] as String));
    if (candidates.isEmpty) return null;
    final medium = candidates
        .where((p) => p['difficulty'] == 'medium')
        .toList();
    final pool = medium.isEmpty ? candidates : medium;
    final problem = pool[practice.random.nextInt(pool.length)];
    final id = newId();
    final session = {
      'id': id,
      'problem_id': problem['id'],
      'shown_at': practice.clock().toUtc().toIso8601String(),
    };
    await store.commit([store.row('blind_sessions', id, session)]);
    return session;
  });

  Future<void> guess(String id, String? node) => store.write(() async {
    final session = store.get('blind_sessions', id)!;
    if (session['guess_at'] != null || session['skipped'] == true) return;
    if (node != null && !store.validSubpattern(node)) {
      throw const FormatException('Choose a sub-pattern from the catalogue.');
    }
    final now = practice.clock();
    await store.commit([
      store.row('blind_sessions', id, {
        ...session,
        'guess': node,
        'guess_at': now.toUtc().toIso8601String(),
        'guess_seconds': max(
          0,
          now.difference(recordTime(session, 'shown_at')!).inSeconds,
        ),
      }),
    ]);
  });

  Future<void> skip(String id) => store.write(() async {
    final session = pending;
    if (session?['id'] != id) return;
    await store.commit([
      store.row('blind_sessions', id, {...session!, 'skipped': true}),
    ]);
  });
}

class BlindPracticePage extends StatefulWidget {
  const BlindPracticePage({super.key, required this.blind});
  final BlindPractice blind;

  @override
  State<BlindPracticePage> createState() => _BlindPracticePageState();
}

class _BlindPracticePageState extends State<BlindPracticePage> {
  BlindPractice get blind => widget.blind;
  bool busy = false;
  bool empty = false;

  Future<void> _run(Future<void> Function() action) async {
    setState(() => busy = true);
    try {
      await action();
    } catch (error) {
      if (mounted) notice(context, error.toString());
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> _log(Record session, Record problem) => Navigator.push<void>(
    context,
    MaterialPageRoute(
      builder: (route) => Scaffold(
        appBar: AppBar(title: const Text('Log blind attempt')),
        body: Logger(
          store: blind.store,
          problem: problem,
          initialText:
              'TITLE: ${problem['title']}\nCONFIDENCE:\nCODE:\n\nNOTES:\n',
          practice: PracticeLog(
            context: 'blind',
            blindId: session['id'] as String,
            guess: session['guess'] as String?,
            recognition: session['guess_seconds'] as int,
          ),
          onSaved: () => Navigator.pop(route),
        ),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final session = blind.pending;
    final problem = session == null
        ? null
        : blind.store.get('problems', session['problem_id'] as String);
    final recorded = session?['guess_at'] != null;
    return Scaffold(
      appBar: AppBar(title: const Text('Blind practice')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 20, 24),
        children: [
          if (session == null || problem == null)
            NeobrutalistBox(
              badge: 'Blind practice',
              tone: 'teal',
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    empty
                        ? 'There are no unseen problems with a statement or link in your library.'
                        : 'Open an unseen problem, record your first guess, then log your solution and confirm the pattern.',
                  ),
                  const SizedBox(height: 12),
                  FilledButton(
                    onPressed: busy
                        ? null
                        : () => _run(() async {
                            empty = await blind.open() == null;
                          }),
                    child: const Text('Open blind problem'),
                  ),
                ],
              ),
            )
          else ...[
            NeobrutalistBox(
              badge: problem['title'] as String,
              tone: 'teal',
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (nonEmpty(problem['statement']) case final statement?)
                    SelectableText(statement),
                  if (sheetUrl(problem['url']) case final url?)
                    TextButton.icon(
                      onPressed: busy
                          ? null
                          : () => _run(
                              () => platform.invokeMethod<void>(
                                'openUrl',
                                url.toString(),
                              ),
                            ),
                      icon: const Icon(Icons.open_in_new),
                      label: const Text('Open problem source'),
                    ),
                ],
              ),
            ),
            if (recorded) ...[
              Text(
                'First guess recorded in ${session['guess_seconds']} seconds.',
              ),
              FilledButton(
                onPressed: busy
                    ? null
                    : () => _run(() => _log(session, problem)),
                child: const Text('Log attempt'),
              ),
            ] else ...[
              FilledButton(
                onPressed: busy
                    ? null
                    : () => _run(() async {
                        final node = await chooseSubpattern(
                          context,
                          blind.store,
                        );
                        if (node != null)
                          await blind.guess(session['id'] as String, node);
                      }),
                child: const Text('Guess the pattern'),
              ),
              TextButton(
                onPressed: busy
                    ? null
                    : () => _run(
                        () => blind.guess(session['id'] as String, null),
                      ),
                child: const Text('I don’t know'),
              ),
            ],
            TextButton(
              onPressed: busy
                  ? null
                  : () => _run(() => blind.skip(session['id'] as String)),
              child: const Text('Skip problem'),
            ),
          ],
        ],
      ),
    );
  }
}
