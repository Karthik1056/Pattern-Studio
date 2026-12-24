import 'dart:async';

import 'package:flutter/material.dart';

import 'daily.dart';
import 'logger.dart';
import 'paste.dart';
import 'practice_selection.dart';
import 'revision_pages.dart';
import 'sheet_data.dart';
import 'store.dart';
import 'studio.dart';
import 'weekly_revision.dart';

Future<void> _openProblemLink(BuildContext context, Uri url) async {
  try {
    await platform.invokeMethod<void>('openUrl', url.toString());
  } catch (_) {
    if (context.mounted) notice(context, 'Could not open the problem link.');
  }
}

class TodayPage extends StatefulWidget {
  const TodayPage({
    super.key,
    required this.practice,
    required this.generation,
    required this.onLog,
    required this.onSheets,
  });

  final DailyPractice practice;
  final GenerationConfig generation;
  final VoidCallback onLog;
  final VoidCallback onSheets;

  @override
  State<TodayPage> createState() => _TodayPageState();
}

class _TodayPageState extends State<TodayPage> {
  DailyPractice get practice => widget.practice;
  late final revision = WeeklyRevision(practice);
  late final AppLifecycleListener lifecycle;
  late final Timer dateCheck;
  String? olderDay;
  String? error;
  bool busy = false;

  @override
  void initState() {
    super.initState();
    lifecycle = AppLifecycleListener(onResume: _refreshDay);
    dateCheck = Timer.periodic(
      const Duration(minutes: 1),
      (_) => _refreshDay(),
    );
    _refreshDay();
  }

  @override
  void dispose() {
    lifecycle.dispose();
    dateCheck.cancel();
    super.dispose();
  }

  Future<void> _refreshDay() async {
    final current = practice.card(practice.today);
    final newCard = current == null;
    final needsProblem =
        current != null &&
        practice.item(current, 'A')['node_id'] != null &&
        practice.item(current, 'A')['problem_id'] == null;
    if (!newCard && !needsProblem && !revision.needsSession) {
      if (mounted && olderDay != null && practice.graceCard() == null) {
        setState(() => olderDay = null);
      }
      return;
    }
    await _perform(() async {
      if (newCard || needsProblem) {
        await practice.openCard();
        if (mounted) olderDay = null;
      }
      if (revision.needsSession) await revision.openWeek();
    });
  }

  Future<void> _perform(Future<void> Function() action) async {
    if (busy) return;
    setState(() {
      busy = true;
      error = null;
    });
    try {
      await action();
    } catch (failure) {
      if (mounted) setState(() => error = failure.toString());
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> _openTask(String day, String slot) async {
    final saved = await practice.start(day, slot);
    if (!mounted) return;
    var selected = practice.item(saved, slot);
    if (!mounted) return;
    final id = selected['problem_id'] as String?;
    if (id == null) {
      if (slot == 'B') widget.onSheets();
      if (slot == 'A')
        notice(context, 'No linked problem is available for this subpattern.');
      return;
    }
    final sheetItem = selected['sheet_item_id'] as String?;
    final link = sheetItem == null
        ? PracticeLog(
            context: slot == 'A' ? 'daily_a' : 'daily_b',
            suggested: slot == 'A' ? selected['node_id'] as String? : null,
            day: day,
            slot: slot,
          )
        : practice.sheetLog(
            practice.store.get('sheet_items', sheetItem)!,
            day: day,
          );
    await Navigator.push<void>(
      context,
      MaterialPageRoute(
        builder: (_) => ProblemPage(
          store: practice.store,
          problem: practice.store.get('problems', id)!,
          practice: link,
        ),
      ),
    );
  }

  Future<void> _surprise(String day) async {
    final existing = practice.revealForDay(day);
    final mode =
        existing?.mode ??
        await showModalBottomSheet<SurpriseMode>(
          context: context,
          showDragHandle: true,
          builder: (sheet) => SafeArea(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final mode in SurpriseMode.values)
                  ListTile(
                    title: Text(mode.label),
                    onTap: () => Navigator.pop(sheet, mode),
                  ),
              ],
            ),
          ),
        );
    if (mode == null || !mounted) return;
    final reveal = existing ?? await practice.openSurprise(day, mode);
    if (!mounted) return;
    if (reveal == null) {
      final hasSolved = practice.store
          .entries('attempts')
          .any((a) => a['result'] == 'solved');
      notice(
        context,
        hasSolved
            ? 'No eligible problem for this mode today. Try another mode.'
            : 'Solve a few problems first. Surprise can resurface a solve after three days.',
      );
      return;
    }
    await Navigator.push<void>(
      context,
      MaterialPageRoute(
        builder: (_) =>
            SurprisePage(practice: practice, encounterId: reveal.id),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final today = practice.today;
    final grace = practice.graceCard();
    final saved = practice.card(olderDay ?? today);
    if (saved == null) {
      return Center(
        child: error == null
            ? const CircularProgressIndicator()
            : FilledButton(
                onPressed: _refreshDay,
                child: const Text('Retry opening Daily Card'),
              ),
      );
    }
    final day = saved['id'] as String;
    final streak = practice.streaks();
    final a = practice.item(saved, 'A');
    final b = practice.item(saved, 'B');
    final node = a['node_id'] as String?;
    final nodeRecord = practice.store.nodes
        .where((n) => n['id'] == node)
        .firstOrNull;
    final parent = practice.store.nodes
        .where((n) => n['id'] == nodeRecord?['parent_id'])
        .firstOrNull;
    final aProblem = a['problem_id'] is String
        ? practice.store.get('problems', a['problem_id'] as String)
        : null;
    final bProblem = b['problem_id'] as String?;
    final stateA = practice.status(saved, 'A');
    final stateB = practice.status(saved, 'B');
    final stateC = practice.status(saved, 'C');
    final reveal = practice.revealForDay(day);
    final due = practice.reviewsDue().map((r) => r.latest['id']).toSet().length;
    final complete = (saved['goal'] as String)
        .split('')
        .every((slot) => practice.status(saved, slot) == 'Done');
    final date = MaterialLocalizations.of(
      context,
    ).formatFullDate(DateTime.parse(day));
    return _AmbientPaperBackground(
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
        children: [
          _TodayReveal(
            index: 0,
            child: Text(
              date,
              style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                fontWeight: FontWeight.w600,
                letterSpacing: -0.4,
              ),
            ),
          ),
          if (grace != null)
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton(
                onPressed: busy
                    ? null
                    : () => setState(
                        () => olderDay = olderDay == null
                            ? grace['id'] as String
                            : null,
                      ),
                child: Text(
                  olderDay == null
                      ? 'Finish yesterday’s card'
                      : 'Return to today',
                ),
              ),
            ),
          if (error case final message?)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                message,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ),
          const SizedBox(height: 18),
          _TodayReveal(
            index: 1,
            child: _TaskCard(
              icon: Icons.psychology_outlined,
              label: 'Pattern of the Day',
              status: stateA,
              title:
                  aProblem?['title'] as String? ??
                  (node == null ? null : practice.nodeName(node)),
              description: node == null
                  ? null
                  : 'Pattern: ${parent?['name'] ?? ''}\nSubpattern: ${practice.nodeName(node)}',
              actions: [
                if (node != null && stateA != 'Expired') ...[
                  FilledButton(
                    onPressed: busy
                        ? null
                        : () => _perform(() => _openTask(day, 'A')),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text("Open today's problem"),
                        const SizedBox(width: 6),
                        const Icon(Icons.arrow_forward_rounded, size: 17),
                      ],
                    ),
                  ),
                  TextButton(
                    onPressed: busy
                        ? null
                        : () => _perform(() async {
                            final drill = await practice.openDrill(day);
                            if (!context.mounted) return;
                            if (drill == null) {
                              notice(
                                context,
                                'This drill needs one target and two confusable problems with usable text.',
                              );
                              return;
                            }
                            await Navigator.push<void>(
                              context,
                              MaterialPageRoute(
                                builder: (_) =>
                                    DrillPage(practice: practice, drill: drill),
                              ),
                            );
                          }),
                    child: const Text('Recognition drill'),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 12),
          _TodayReveal(
            index: 2,
            child: _TaskCard(
              icon: Icons.checklist,
              label: 'DSA Problem of the Day',
              status: stateB,
              title: bProblem == null
                  ? null
                  : practice.store.get('problems', bProblem)?['title']
                        as String?,
              actions: [
                if (stateB != 'Expired')
                  FilledButton(
                    onPressed: busy
                        ? null
                        : () => _perform(() => _openTask(day, 'B')),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          bProblem == null ? 'Browse sheets' : 'Open problem',
                        ),
                        const SizedBox(width: 6),
                        const Icon(Icons.arrow_forward_rounded, size: 17),
                      ],
                    ),
                  ),
                if (bProblem != null &&
                    saved['skipped_b'] == null &&
                    !['Done', 'Expired'].contains(stateB))
                  TextButton(
                    onPressed: busy
                        ? null
                        : () => _perform(() async {
                            await practice.skipB(day);
                          }),
                    child: const Text('Skip once'),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          _TodayReveal(
            index: 3,
            child: _TaskCard(
              icon: reveal == null ? Icons.lock_outline : Icons.casino_outlined,
              label: 'Surprise',
              status: reveal == null && stateC == 'Pending' ? 'Locked' : stateC,
              actions: [
                if (stateC != 'Expired' || reveal != null)
                  FilledButton(
                    onPressed: busy
                        ? null
                        : () => _perform(() => _surprise(day)),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          reveal == null ? 'Reveal Surprise' : 'Open Surprise',
                        ),
                        const SizedBox(width: 6),
                        const Icon(Icons.arrow_forward_rounded, size: 17),
                      ],
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          NeobrutalistBox(
            tone: 'neutral',
            shadowOffset: 3,
            margin: const EdgeInsets.only(bottom: 10),
            padding: EdgeInsets.zero,
            child: ListTile(
              dense: true,
              leading: const Icon(Icons.checklist_outlined),
              title: const Text('Due today'),
              subtitle: due > 0 ? Text('$due') : null,
              trailing: const Icon(Icons.chevron_right),
              onTap: () => _perform(
                () => Navigator.push<void>(
                  context,
                  MaterialPageRoute(
                    builder: (_) => DueReviewsPage(practice: practice),
                  ),
                ),
              ),
            ),
          ),
          NeobrutalistBox(
            tone: 'blue',
            shadowOffset: 3,
            margin: EdgeInsets.zero,
            padding: EdgeInsets.zero,
            child: ListTile(
              dense: true,
              leading: const Icon(Icons.event_repeat_outlined),
              title: const Text('Weekly revision'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => _perform(
                () => Navigator.push<void>(
                  context,
                  MaterialPageRoute(
                    builder: (_) => WeeklyRevisionPage(revision: revision),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Staggered ease-out entrance for Daily Card sections, respecting reduced motion.
class _TodayReveal extends StatefulWidget {
  const _TodayReveal({required this.index, required this.child});

  final int index;
  final Widget child;

  @override
  State<_TodayReveal> createState() => _TodayRevealState();
}

class _TodayRevealState extends State<_TodayReveal>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _opacity;
  late final Animation<Offset> _offset;
  late final Animation<double> _scale;
  bool _started = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 260),
    );
    const curve = Cubic(0.23, 1, 0.32, 1);
    final curved = CurvedAnimation(parent: _controller, curve: curve);
    _opacity = curved;
    _offset = Tween<Offset>(
      begin: const Offset(0, 0.03),
      end: Offset.zero,
    ).animate(curved);
    _scale = Tween<double>(begin: 0.97, end: 1.0).animate(curved);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (MediaQuery.disableAnimationsOf(context)) {
      _controller.value = 1;
      return;
    }
    Future<void>.delayed(Duration(milliseconds: widget.index * 55), () {
      if (mounted) _controller.forward();
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.disableAnimationsOf(context)) return widget.child;
    return FadeTransition(
      opacity: _opacity,
      child: SlideTransition(
        position: _offset,
        child: ScaleTransition(scale: _scale, child: widget.child),
      ),
    );
  }
}

/// Gentle breathing ambient paper glow behind the Daily Card list.
class _AmbientPaperBackground extends StatefulWidget {
  const _AmbientPaperBackground({required this.child});

  final Widget child;

  @override
  State<_AmbientPaperBackground> createState() =>
      _AmbientPaperBackgroundState();
}

class _AmbientPaperBackgroundState extends State<_AmbientPaperBackground>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulse;

  @override
  void initState() {
    super.initState();
    _pulse = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 6),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _pulse.stop();
      _pulse.value = 1;
    } else if (_pulse.status == AnimationStatus.dismissed) {
      _pulse.forward();
    }
  }

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    if (MediaQuery.disableAnimationsOf(context)) return widget.child;
    return AnimatedBuilder(
      animation: _pulse,
      builder: (context, child) {
        final t = Curves.easeInOut.transform(_pulse.value);
        return DecoratedBox(
          decoration: BoxDecoration(
            gradient: RadialGradient(
              center: Alignment(-0.6 + t * 1.2, -0.75 + t * 0.25),
              radius: 1.15,
              colors: [
                scheme.primaryContainer.withValues(alpha: 0.45),
                scheme.surface,
              ],
            ),
          ),
          child: child,
        );
      },
      child: widget.child,
    );
  }
}

/// Small robot-like bobbing/blinking companion icon for card headers.
class _BotIcon extends StatefulWidget {
  const _BotIcon({required this.icon, required this.color});

  final IconData icon;
  final Color color;

  @override
  State<_BotIcon> createState() => _BotIconState();
}

class _BotIconState extends State<_BotIcon>
    with SingleTickerProviderStateMixin {
  late final AnimationController _bob;

  @override
  void initState() {
    super.initState();
    _bob = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _bob.stop();
      _bob.value = 0;
    } else if (_bob.status == AnimationStatus.dismissed) {
      _bob.forward();
    }
  }

  @override
  void dispose() {
    _bob.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.disableAnimationsOf(context)) {
      return Icon(widget.icon, size: 18, color: widget.color);
    }
    return AnimatedBuilder(
      animation: _bob,
      builder: (context, child) {
        final wave = Curves.easeInOut.transform(1 - (2 * _bob.value - 1).abs());
        return Transform.translate(
          offset: Offset(0, -2.5 * wave),
          child: Transform.rotate(angle: 0.08 * wave, child: child),
        );
      },
      child: Container(
        padding: const EdgeInsets.all(6),
        decoration: BoxDecoration(
          color: widget.color.withValues(alpha: 0.10),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Icon(widget.icon, size: 17, color: widget.color),
      ),
    );
  }
}

class _TaskCard extends StatefulWidget {
  const _TaskCard({
    required this.icon,
    required this.label,
    required this.status,
    this.title,
    this.description,
    required this.actions,
  });

  final IconData icon;
  final String label;
  final String status;
  final String? title;
  final String? description;
  final List<Widget> actions;

  @override
  State<_TaskCard> createState() => _TaskCardState();
}

class _TaskCardState extends State<_TaskCard> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final done = widget.status == 'Done';
    final pillBg = done ? scheme.primaryContainer : scheme.surface;
    final pillFg = done ? scheme.onPrimaryContainer : scheme.onSurfaceVariant;
    final noAnim = MediaQuery.disableAnimationsOf(context);
    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onTapDown: (_) => setState(() => _pressed = true),
      onTapUp: (_) => setState(() => _pressed = false),
      onTapCancel: () => setState(() => _pressed = false),
      child: AnimatedScale(
        scale: _pressed && !noAnim ? 0.985 : 1.0,
        duration: noAnim ? Duration.zero : const Duration(milliseconds: 120),
        curve: const Cubic(0.23, 1, 0.32, 1),
        child: SketchSurface(
          shadowOffset: 4,
          seed: widget.label.codeUnits.fold<int>(5, (a, b) => a + b),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    _BotIcon(icon: widget.icon, color: scheme.secondary),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        widget.label,
                        style: Theme.of(context).textTheme.titleSmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                    AnimatedSwitcher(
                      duration: noAnim
                          ? Duration.zero
                          : const Duration(milliseconds: 180),
                      switchInCurve: const Cubic(0.23, 1, 0.32, 1),
                      switchOutCurve: const Cubic(0.23, 1, 0.32, 1),
                      transitionBuilder: (child, animation) => noAnim
                          ? child
                          : FadeTransition(
                              opacity: animation,
                              child: ScaleTransition(
                                scale: Tween<double>(
                                  begin: 0.94,
                                  end: 1.0,
                                ).animate(animation),
                                child: child,
                              ),
                            ),
                      child: Container(
                        key: ValueKey(widget.status),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: pillBg,
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(
                            color: sketchBorderColor(context),
                            width: 1.5,
                          ),
                        ),
                        child: Text(
                          widget.status,
                          style: Theme.of(context).textTheme.labelSmall
                              ?.copyWith(
                                color: pillFg,
                                fontWeight: FontWeight.w600,
                              ),
                        ),
                      ),
                    ),
                  ],
                ),
                if (widget.description case final description?) ...[
                  const SizedBox(height: 12),
                  Text(
                    description,
                    style: Theme.of(context).textTheme.bodyMedium,
                  ),
                ],
                if (widget.title case final name?) ...[
                  const SizedBox(height: 12),
                  Text(
                    name,
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
                if (widget.actions.isNotEmpty) ...[
                  const SizedBox(height: 14),
                  Wrap(spacing: 10, runSpacing: 8, children: widget.actions),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class SheetsPage extends StatefulWidget {
  const SheetsPage({super.key, required this.practice});

  final DailyPractice practice;

  @override
  State<SheetsPage> createState() => _SheetsPageState();
}

class _SheetsPageState extends State<SheetsPage> {
  bool importing = false;

  Future<void> _import({required bool paste}) async {
    if (importing) return;
    setState(() => importing = true);
    try {
      final file = paste
          ? await askForText(context, 'Paste sheet data', 'CSV or JSON', '')
          : await platform.invokeMethod<String>('import');
      if (file == null || !mounted) return;
      final added = await widget.practice.store.importSheetFile(file);
      if (mounted) notice(context, '$added sheet items added.');
    } catch (error) {
      if (mounted) notice(context, error.toString());
    } finally {
      if (mounted) setState(() => importing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final practice = widget.practice;
    final index = practice.history;
    final active = practice.settings['active_sheet'];
    final sheets = practice.store.entries('sheets');
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            FilledButton.icon(
              onPressed: importing ? null : () => _import(paste: false),
              icon: const Icon(Icons.file_open_outlined),
              label: const Text('Import CSV or JSON'),
            ),
            OutlinedButton(
              onPressed: importing ? null : () => _import(paste: true),
              child: const Text('Paste sheet'),
            ),
          ],
        ),
        const SizedBox(height: 12),
        if (!sheets.any(
          (s) =>
              s['id'] == 'striver-a2z' &&
              practice.sheetItems('striver-a2z').isNotEmpty,
        ))
          const NeobrutalistBox(
            badge: 'Upload a Striver sheet',
            tone: 'teal',
            shadowOffset: 3,
            margin: EdgeInsets.only(bottom: 12),
            child: Text(
              'Open Striver A2Z below, export its CSV template, fill in your problems and remove empty rows. Then use Import your Striver list. CSV and JSON are supported; pasted web pages and PDFs are not.',
            ),
          ),
        NeobrutalistBox(
          tone: 'blue',
          shadowOffset: 3,
          margin: const EdgeInsets.only(bottom: 12),
          padding: EdgeInsets.zero,
          child: ListTile(
            leading: const Icon(Icons.tag),
            title: const Text('LeetCode topics'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => Navigator.push<void>(
              context,
              MaterialPageRoute(
                builder: (_) => LeetCodeTopics(store: practice.store),
              ),
            ),
          ),
        ),
        for (final sheet in sheets)
          Builder(
            builder: (context) {
              final id = sheet['id'] as String;
              final items = practice.sheetItems(id);
              final solved = items
                  .where(
                    (item) => index.isSolved(
                      practice.store.get(
                        'problems',
                        item['problem_id'] as String,
                      )!,
                    ),
                  )
                  .length;
              return SketchSurface(
                margin: const EdgeInsets.only(bottom: 12),
                shadowOffset: 3,
                seed: id.codeUnits.fold<int>(19, (a, b) => a + b),
                child: Material(
                  color: Colors.transparent,
                  borderRadius: BorderRadius.circular(8),
                  clipBehavior: Clip.antiAlias,
                  child: ListTile(
                    title: Text(sheet['name'] as String),
                    subtitle: Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '$solved / ${items.length} solved${active == id ? ' · Active' : ''}',
                          ),
                          const SizedBox(height: 5),
                          if (items.isNotEmpty)
                            LinearProgressIndicator(value: solved / items.length),
                        ],
                      ),
                    ),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () async {
                      await Navigator.push<void>(
                        context,
                        MaterialPageRoute(
                          builder: (_) =>
                              SheetDetail(practice: practice, sheet: sheet),
                        ),
                      );
                      if (mounted) setState(() {});
                    },
                  ),
                ),
              );
            },
          ),
      ],
    );
  }
}

class SheetDetail extends StatefulWidget {
  const SheetDetail({super.key, required this.practice, required this.sheet});
  final DailyPractice practice;
  final Record sheet;

  @override
  State<SheetDetail> createState() => _SheetDetailState();
}

class _SheetDetailState extends State<SheetDetail> {
  static const _sectionPageSize = 40;
  DailyPractice get practice => widget.practice;
  bool trackView = false;
  bool revisionOnly = false;
  final _sectionLimits = <String, int>{};

  String _levelFor(Record item) {
    final override = nonEmpty(item['level_label'])?.toLowerCase();
    if (override == 'basic') return 'Basic';
    if (override == 'pro') return 'Pro';
    if (override == 'core') return 'Core';
    final primary = (item['pattern_ids'] as List)
        .whereType<String>()
        .firstOrNull;
    if (primary == null) return 'Core';
    final node = practice.store.nodeById(primary);
    final tier = node?['tier'] as int? ?? 2;
    if (tier <= 1) return 'Basic';
    if (tier >= 4) return 'Pro';
    return 'Core';
  }

  Future<void> _toggleStar(String problemId) async {
    final starred = (practice.store.preferences['starred_problems'] as List)
        .cast<String>()
        .toList();
    if (starred.contains(problemId)) {
      starred.remove(problemId);
    } else {
      starred.add(problemId);
    }
    await practice.store.setPreferences({'starred_problems': starred});
    if (mounted) setState(() {});
  }

  Widget _levelStat(BuildContext context, String label, int solved, int total) {
    final scheme = Theme.of(context).colorScheme;
    final ratio = total == 0 ? 0.0 : solved / total;
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          color: scheme.surface,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: scheme.outlineVariant),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              style: Theme.of(
                context,
              ).textTheme.labelSmall?.copyWith(color: scheme.onSurfaceVariant),
            ),
            const SizedBox(height: 2),
            Text(
              '$solved / $total',
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                fontWeight: FontWeight.w700,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
            const SizedBox(height: 4),
            ClipRRect(
              borderRadius: BorderRadius.circular(999),
              child: LinearProgressIndicator(
                value: ratio,
                minHeight: 4,
                backgroundColor: scheme.outlineVariant.withValues(alpha: 0.4),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final id = widget.sheet['id'] as String;
    final items = practice.sheetItems(id);
    final index = practice.history;
    final hidePatterns =
        practice.store.preferences['hide_pattern_names'] as bool? ?? true;
    final starred = (practice.store.preferences['starred_problems'] as List)
        .cast<String>()
        .toSet();
    final sections = <String, Map<String, List<Record>>>{};
    for (final section
        in (widget.sheet['sections'] as List? ?? []).cast<String>()) {
      sections[section] = {};
    }
    Record problem(Record item) =>
        practice.store.get('problems', item['problem_id'] as String)!;

    final visibleItems = revisionOnly
        ? items.where((i) => starred.contains(i['problem_id'])).toList()
        : items;
    for (final item in visibleItems) {
      sections
          .putIfAbsent(item['section'] as String, () => {})
          .putIfAbsent(item['subsection'] as String? ?? '', () => [])
          .add(item);
    }
    final active = practice.settings['active_sheet'] == id;
    int solvedCount(List<Record> list) =>
        list.where((i) => index.isSolved(problem(i))).length;
    String progress(List<Record> list) =>
        '${solvedCount(list)} / ${list.length}';
    final totalSolved = solvedCount(items);
    final totalRatio = items.isEmpty ? 0.0 : totalSolved / items.length;
    final counts = {
      for (final lvl in ['Basic', 'Core', 'Pro'])
        lvl: (
          solved: items
              .where((i) => _levelFor(i) == lvl && index.isSolved(problem(i)))
              .length,
          total: items.where((i) => _levelFor(i) == lvl).length,
        ),
    };
    final unsolved = items.where((i) => !index.isSolved(problem(i))).toList();

    final sectionEntries = sections.entries.toList(growable: false);

    return Scaffold(
      appBar: AppBar(title: Text(widget.sheet['name'] as String)),
      body: CustomScrollView(
        slivers: [
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
            sliver: SliverToBoxAdapter(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
          SketchSurface(
            shadowOffset: 4,
            seed: 55,
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          '$totalSolved / ${items.length} solved',
                          style: Theme.of(context).textTheme.titleLarge
                              ?.copyWith(
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
                              ),
                        ),
                      ),
                      Text(
                        '${(totalRatio * 100).round()}%',
                        style: Theme.of(context).textTheme.titleMedium
                            ?.copyWith(
                              color: scheme.secondary,
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                            ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(999),
                    child: LinearProgressIndicator(
                      value: totalRatio,
                      minHeight: 7,
                      backgroundColor: scheme.outlineVariant.withValues(
                        alpha: 0.4,
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      _levelStat(
                        context,
                        'Basic',
                        counts['Basic']!.solved,
                        counts['Basic']!.total,
                      ),
                      const SizedBox(width: 8),
                      _levelStat(
                        context,
                        'Core',
                        counts['Core']!.solved,
                        counts['Core']!.total,
                      ),
                      const SizedBox(width: 8),
                      _levelStat(
                        context,
                        'Pro',
                        counts['Pro']!.solved,
                        counts['Pro']!.total,
                      ),
                    ],
                  ),
                  if (unsolved.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        FilledButton.icon(
                          onPressed: () async {
                            final next = unsolved.first;
                            await Navigator.push<void>(
                              context,
                              MaterialPageRoute(
                                builder: (_) => ProblemPage(
                                  store: practice.store,
                                  problem: problem(next),
                                  practice: practice.sheetLog(next),
                                ),
                              ),
                            );
                            if (mounted) setState(() {});
                          },
                          icon: const Icon(Icons.play_arrow_rounded, size: 18),
                          label: const Text('Continue'),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              ChoiceChip(
                label: const Text('Sheet'),
                selected: !trackView,
                onSelected: (_) => setState(() => trackView = false),
              ),
              ChoiceChip(
                label: const Text('Track'),
                selected: trackView,
                onSelected: (_) => setState(() => trackView = true),
              ),
              ChoiceChip(
                label: const Text('All'),
                selected: !revisionOnly,
                onSelected: (_) => setState(() => revisionOnly = false),
              ),
              ChoiceChip(
                label: Text(
                  'Revision (${starred.intersection(items.map((i) => i['problem_id']).toSet()).length})',
                ),
                selected: revisionOnly,
                onSelected: (_) => setState(() => revisionOnly = true),
              ),
              FilterChip(
                label: const Text('Hide patterns'),
                selected: hidePatterns,
                onSelected: (value) async {
                  await practice.store.setPreferences({
                    'hide_pattern_names': value,
                  });
                  if (mounted) setState(() {});
                },
              ),
            ],
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Active sheet'),
            value: active,
            onChanged: (enabled) async {
              await practice.configure({'active_sheet': enabled ? id : null});
              if (mounted) setState(() {});
            },
          ),
          if (widget.sheet['sections'] != null)
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Import your Striver list'),
              subtitle: const Text(
                'Your CSV or JSON will use these section names if they match.',
              ),
              trailing: const Icon(Icons.file_open_outlined),
              onTap: () async {
                try {
                  final text = await platform.invokeMethod<String>('import');
                  if (text == null || !mounted) return;
                  final added = await practice.store.importSheetFile(
                    text,
                    name: widget.sheet['name'] as String,
                  );
                  if (mounted) setState(() {});
                  if (context.mounted) {
                    notice(context, '$added sheet items added.');
                  }
                } catch (error) {
                  if (context.mounted) notice(context, error.toString());
                }
              },
            ),
                ],
              ),
            ),
          ),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            sliver: SliverList.builder(
              itemCount: sectionEntries.length,
              itemBuilder: (context, sectionIndex) {
                final section = sectionEntries[sectionIndex];
                final flat = section.value.values.expand((g) => g).toList();
                if (trackView) {
                  final done = solvedCount(flat);
                  final ratio = flat.isEmpty ? 0.0 : done / flat.length;
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(child: Text(section.key)),
                            Text(
                              '$done / ${flat.length}',
                              style: Theme.of(context).textTheme.bodyMedium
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
                            value: ratio,
                            minHeight: 6,
                            backgroundColor: scheme.outlineVariant.withValues(
                              alpha: 0.4,
                            ),
                          ),
                        ),
                      ],
                    ),
                  );
                }
                if (revisionOnly && flat.isEmpty) {
                  return const SizedBox.shrink();
                }
                final done = solvedCount(flat);
                final ratio = flat.isEmpty ? 0.0 : done / flat.length;
                final limit = _sectionLimits[section.key] ?? _sectionPageSize;
                final tileChildren = <Widget>[];
                for (final topic in section.value.entries) {
                  final topicKey = '${section.key}::${topic.key}';
                  final topicLimit = topic.key.isEmpty
                      ? limit
                      : (_sectionLimits[topicKey] ?? _sectionPageSize);
                  final topicRows = <Widget>[];
                  final shown = topic.value.length < topicLimit
                      ? topic.value.length
                      : topicLimit;
                  for (var i = 0; i < shown; i++) {
                    final item = topic.value[i];
                    final prob = problem(item);
                    topicRows.add(
                      _sheetRow(
                        i + 1,
                        item,
                        prob,
                        index.forProblem(prob),
                        hidePatterns: hidePatterns,
                        starred: starred.contains(item['problem_id']),
                      ),
                    );
                  }
                  final remaining = topic.value.length - shown;
                  if (remaining > 0) {
                    topicRows.add(
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
                        child: OutlinedButton(
                          onPressed: () => setState(() {
                            final key = topic.key.isEmpty
                                ? section.key
                                : topicKey;
                            _sectionLimits[key] = topicLimit + _sectionPageSize;
                          }),
                          child: Text('Show more ($remaining remaining)'),
                        ),
                      ),
                    );
                  }
                  if (topic.key.isNotEmpty) {
                    final topicDone = solvedCount(topic.value);
                    final topicRatio = topic.value.isEmpty
                        ? 0.0
                        : topicDone / topic.value.length;
                    tileChildren.add(
                      ExpansionTile(
                        key: PageStorageKey(topicKey),
                        initiallyExpanded: false,
                        tilePadding: const EdgeInsets.only(left: 24, right: 16),
                        childrenPadding: const EdgeInsets.only(left: 12),
                        title: Text(topic.key),
                        subtitle: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('$topicDone / ${topic.value.length} solved'),
                            const SizedBox(height: 3),
                            ClipRRect(
                              borderRadius: BorderRadius.circular(999),
                              child: LinearProgressIndicator(
                                value: topicRatio,
                                minHeight: 3,
                                backgroundColor: scheme.outlineVariant
                                    .withValues(alpha: 0.35),
                              ),
                            ),
                          ],
                        ),
                        children: topicRows,
                      ),
                    );
                  } else {
                    tileChildren.addAll(topicRows);
                  }
                }
                return ExpansionTile(
                  key: PageStorageKey(section.key),
                  title: Text(section.key),
                  subtitle: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('$done / ${flat.length} solved'),
                      const SizedBox(height: 4),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(999),
                        child: LinearProgressIndicator(
                          value: ratio,
                          minHeight: 4,
                          backgroundColor: scheme.outlineVariant.withValues(
                            alpha: 0.4,
                          ),
                        ),
                      ),
                    ],
                  ),
                  children: tileChildren,
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _sheetRow(
    int order,
    Record item,
    Record problem,
    List<Record> attempts, {
    required bool hidePatterns,
    required bool starred,
  }) {
    final scheme = Theme.of(context).colorScheme;
    final solved = attempts.where(countsAsSolved).firstOrNull;
    final primary = (item['pattern_ids'] as List)
        .whereType<String>()
        .firstOrNull;
    final patternLabel = primary == null
        ? null
        : (solved == null && hidePatterns ? '?' : practice.nodeName(primary));
    final level = _levelFor(item);
    return ListTile(
      leading: Icon(
        solved != null ? Icons.check_circle : Icons.radio_button_unchecked,
        color: solved != null ? scheme.secondary : scheme.onSurfaceVariant,
      ),
      title: Row(
        children: [
          Text(
            '$order. ',
            style: TextStyle(
              color: scheme.onSurfaceVariant,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
          Expanded(child: Text(problem['title'] as String)),
        ],
      ),
      subtitle: Text(
        [
          ?nonEmpty(problem['difficulty']),
          level,
          if (patternLabel != null) patternLabel,
          solved == null
              ? '${attempts.length} attempts'
              : 'Solved ${attemptDay(solved) ?? ''}',
        ].join(' · '),
      ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton(
            tooltip: starred ? 'Remove revision star' : 'Star for revision',
            icon: Icon(
              starred ? Icons.star_rounded : Icons.star_outline_rounded,
              color: starred ? scheme.secondary : scheme.onSurfaceVariant,
            ),
            onPressed: () => _toggleStar(item['problem_id'] as String),
          ),
          PopupMenuButton<String>(
            tooltip: 'Edit sheet entry',
            icon: const Icon(Icons.more_horiz),
            itemBuilder: (_) => const [
              PopupMenuItem(value: 'placement', child: Text('Edit placement')),
              PopupMenuItem(value: 'patterns', child: Text('Edit patterns')),
            ],
            onSelected: (choice) {
              if (choice == 'patterns') {
                _editPatterns(item);
              } else {
                _editPlacement(item);
              }
            },
          ),
        ],
      ),
      onTap: () async {
        await Navigator.push<void>(
          context,
          MaterialPageRoute(
            builder: (_) => ProblemPage(
              store: practice.store,
              problem: problem,
              practice: practice.sheetLog(item),
            ),
          ),
        );
        if (mounted) setState(() {});
      },
    );
  }

  Future<void> _editPatterns(Record item) async {
    final labels = (item['pattern_ids'] as List).cast<String>().toList();
    final store = practice.store;
    final saved = await showDialog<bool>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, change) => AlertDialog(
          scrollable: true,
          title: const Text('Sheet patterns'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (labels.isEmpty) const Text('No patterns assigned'),
              for (final (index, label) in labels.indexed)
                ListTile(
                  title: Text(practice.nodeName(label)),
                  subtitle: Text(index == 0 ? 'Primary' : 'Secondary'),
                  onTap: index == 0
                      ? null
                      : () => change(() {
                          labels.removeAt(index);
                          labels.insert(0, label);
                        }),
                  trailing: IconButton(
                    tooltip: 'Remove ${practice.nodeName(label)}',
                    icon: const Icon(Icons.close),
                    onPressed: () => change(() => labels.removeAt(index)),
                  ),
                ),
              TextButton.icon(
                onPressed: () async {
                  final label = await chooseSubpattern(context, store);
                  if (label != null &&
                      !labels.contains(label) &&
                      context.mounted) {
                    change(() => labels.add(label));
                  }
                },
                icon: const Icon(Icons.add),
                label: const Text('Add pattern'),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );
    if (saved != true || !mounted) return;
    try {
      await store.updateSheetPatterns(item['id'] as String, labels);
      if (mounted) setState(() {});
    } catch (_) {
      if (mounted) notice(context, 'Could not save the sheet patterns.');
    }
  }

  Future<void> _editPlacement(Record item) async {
    var section = item['section'] as String;
    var topic = item['subsection'] as String? ?? '';
    var order = '${item['order']}';
    final save = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: const Text('Edit sheet placement'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextFormField(
              initialValue: section,
              decoration: const InputDecoration(labelText: 'Section'),
              onChanged: (value) => section = value,
            ),
            TextFormField(
              initialValue: topic,
              decoration: const InputDecoration(labelText: 'Topic'),
              onChanged: (value) => topic = value,
            ),
            TextFormField(
              initialValue: order,
              decoration: const InputDecoration(labelText: 'Order'),
              keyboardType: TextInputType.number,
              onChanged: (value) => order = value,
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialog, true),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    if (save != true || !mounted) return;
    try {
      await practice.store.updateSheetItem(
        item['id'] as String,
        section,
        topic,
        int.tryParse(order.trim()),
      );
      if (mounted) setState(() {});
    } catch (error) {
      if (mounted) notice(context, error.toString());
    }
  }
}

class LeetCodeTopics extends StatefulWidget {
  const LeetCodeTopics({super.key, required this.store});

  final Store store;

  @override
  State<LeetCodeTopics> createState() => _LeetCodeTopicsState();
}

class _LeetCodeTopicsState extends State<LeetCodeTopics> {
  late final tags =
      ((widget.store.seed['recognition'] as Record)['mappings'] as List)
          .cast<Record>()
          .where((row) => row['source'] == 'leetcode')
          .toList();
  var query = '';

  @override
  Widget build(BuildContext context) {
    final visible = tags
        .where((row) => (row['label'] as String).contains(query))
        .toList();
    return Scaffold(
      appBar: AppBar(title: const Text('LeetCode topics')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: TextField(
              decoration: const InputDecoration(
                labelText: 'Find a topic',
                prefixIcon: Icon(Icons.search),
              ),
              onChanged: (value) =>
                  setState(() => query = value.trim().toLowerCase()),
            ),
          ),
          Expanded(
            child: ListView.builder(
              itemCount: visible.length,
              itemBuilder: (_, index) {
                final tag = visible[index];
                final topic = tag['label'] as String;
                final roots = (tag['nodes'] as List).cast<String>();
                final refs = <String, Record>{
                  for (final node in widget.store.subpatterns)
                    if (roots.any(
                      (root) =>
                          node['id'] == root ||
                          (node['id'] as String).startsWith('$root.'),
                    ))
                      for (final ref
                          in (node['canonical'] as List).cast<Record>())
                        if (ref['source'] == 'leetcode' &&
                            ref['verified'] == true &&
                            sheetUrl(ref['url']) != null)
                          ref['source_id'] as String: ref,
                };
                return ExpansionTile(
                  key: PageStorageKey(topic),
                  title: Text(topic),
                  subtitle: Text('${refs.length} verified linked examples'),
                  children: [
                    if (refs.isEmpty)
                      const ListTile(
                        title: Text('No verified references for this topic.'),
                      ),
                    for (final ref in refs.values)
                      ListTile(
                        title: Text(ref['title'] as String),
                        trailing: const Icon(Icons.open_in_new),
                        onTap: () =>
                            _openProblemLink(context, sheetUrl(ref['url'])!),
                      ),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class DrillPage extends StatefulWidget {
  const DrillPage({super.key, required this.practice, required this.drill});
  final DailyPractice practice;
  final Record drill;

  @override
  State<DrillPage> createState() => _DrillPageState();
}

class _DrillPageState extends State<DrillPage> {
  late Record drill = widget.drill;
  late int? picked = drill['picked'] as int?;
  final guesses = <int, String>{};
  bool saving = false;

  @override
  Widget build(BuildContext context) {
    final options = (drill['choices'] as List).cast<Record>();
    final checked = drill['picked'] != null;
    return Scaffold(
      appBar: AppBar(title: const Text('Recognition drill')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(
            'Which problem fits ${widget.practice.nodeName(drill['node_id'] as String)}?',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          for (final (i, option) in options.indexed)
            Card(
              child: Column(
                children: [
                  ListTile(
                    leading: Icon(
                      picked == i
                          ? Icons.radio_button_checked
                          : Icons.radio_button_unchecked,
                    ),
                    title: Text(option['text'] as String),
                    subtitle: checked
                        ? Text(
                            widget.practice.nodeName(
                              option['node_id'] as String,
                            ),
                          )
                        : null,
                    selected: picked == i,
                    onTap: checked || saving
                        ? null
                        : () => setState(() {
                            picked = i;
                            guesses.remove(i);
                          }),
                  ),
                  if (!checked && picked != null && picked != i)
                    TextButton(
                      onPressed: () async {
                        final guess = await chooseSubpattern(
                          context,
                          widget.practice.store,
                        );
                        if (guess != null && mounted) {
                          setState(() => guesses[i] = guess);
                        }
                      },
                      child: Text(
                        guesses[i] == null
                            ? 'Guess this problem’s pattern'
                            : widget.practice.nodeName(guesses[i]!),
                      ),
                    ),
                ],
              ),
            ),
          if (checked)
            Text(
              drill['correct'] == true
                  ? 'Correct · ${drill['seconds']} seconds'
                  : 'Review the pattern beneath each problem.',
            ),
          if (!checked)
            FilledButton(
              onPressed: saving || picked == null
                  ? null
                  : () async {
                      setState(() => saving = true);
                      try {
                        drill = await widget.practice.answerDrill(
                          drill['id'] as String,
                          picked!,
                          guesses,
                        );
                      } catch (error) {
                        if (context.mounted) notice(context, error.toString());
                      } finally {
                        if (mounted) setState(() => saving = false);
                      }
                    },
              child: const Text('Check answers'),
            ),
        ],
      ),
    );
  }
}

class SurprisePage extends StatefulWidget {
  const SurprisePage({
    super.key,
    required this.practice,
    required this.encounterId,
  });
  final DailyPractice practice;
  final String encounterId;

  @override
  State<SurprisePage> createState() => _SurprisePageState();
}

class _SurprisePageState extends State<SurprisePage> {
  DailyPractice get practice => widget.practice;
  String get id => widget.encounterId;
  late final Timer timer;
  String? hint;
  bool busy = false;

  @override
  void initState() {
    super.initState();
    timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted && practice.surpriseAttempt(id) == null) setState(() {});
    });
  }

  @override
  void dispose() {
    timer.cancel();
    super.dispose();
  }

  Future<void> _run(Future<void> Function() action) async {
    if (busy) return;
    setState(() => busy = true);
    try {
      await action();
    } catch (error) {
      if (mounted) notice(context, error.toString());
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> _log(SurpriseReveal reveal) async {
    final session = practice.surpriseLog(id);
    await Navigator.push<void>(
      context,
      MaterialPageRoute(
        builder: (route) => Scaffold(
          appBar: AppBar(title: const Text('Submit Surprise')),
          body: Logger(
            store: practice.store,
            problem: session.problem,
            practice: session.log,
            initialText:
                'TITLE: ${reveal.title}\nRESULT: solved\nLANGUAGE:\n'
                '${reveal.statement == null ? 'DESCRIPTION:\n\n' : ''}CODE:\n\nNOTES:\n',
            onSaved: () => Navigator.pop(route),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final reveal = practice.reveal(id)!;
    final compare = practice.comparison(id);
    final elapsed = practice.clock().difference(reveal.startedAt).inSeconds;
    final time = reveal.mode == SurpriseMode.hard
        ? (2100 - elapsed).clamp(0, 2100)
        : elapsed.clamp(0, 1 << 31);
    return Scaffold(
      appBar: AppBar(title: const Text('Surprise')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(reveal.title, style: Theme.of(context).textTheme.headlineSmall),
          const SizedBox(height: 10),
          if (reveal.relaxed)
            const Text(
              'The repeat cooldown was relaxed because this mode had fewer than five available problems.',
            ),
          if (reveal.statement case final text?) SelectableText(text),
          if (reveal.url case final url?) ...[
            TextButton.icon(
              onPressed: () => _openProblemLink(context, url),
              icon: const Icon(Icons.open_in_new),
              label: const Text('Open problem source'),
            ),
            const Text('You can paste the statement with your solution.'),
          ],
          if (compare == null) ...[
            const SizedBox(height: 16),
            Text(
              '${time ~/ 60}:${(time % 60).toString().padLeft(2, '0')}',
              style: Theme.of(context).textTheme.displayMedium,
            ),
            if (reveal.mode == SurpriseMode.hard && time == 0)
              const Text('35-minute limit reached.'),
            if (hint case final name?) Text('Pattern hint · $name'),
            if (reveal.hintUsed && hint == null)
              const Text('Pattern hint used.'),
            if (reveal.guessRecorded) const Text('Guess recorded.'),
            if (!reveal.guessRecorded) ...[
              const Text('Which pattern do you think this is?'),
              OutlinedButton(
                onPressed: busy
                    ? null
                    : () => _run(() async {
                        final guess = await chooseSubpattern(
                          context,
                          practice.store,
                        );
                        if (guess != null) await practice.guess(id, guess);
                      }),
                child: const Text('Choose sub-pattern'),
              ),
              TextButton(
                onPressed: busy
                    ? null
                    : () => _run(() => practice.guess(id, null)),
                child: const Text('I’m not sure'),
              ),
            ],
            if (reveal.mode != SurpriseMode.hard && hint == null)
              TextButton(
                onPressed: busy
                    ? null
                    : () => _run(() async {
                        hint = await practice.hint(id);
                      }),
                child: const Text('Reveal pattern hint'),
              ),
            FilledButton(
              onPressed: busy || !reveal.guessRecorded
                  ? null
                  : () => _run(() => _log(reveal)),
              child: const Text('Submit solution'),
            ),
          ] else ...[
            const SizedBox(height: 12),
            Text(
              compare.pattern,
              style: Theme.of(context).textTheme.titleLarge,
            ),
            if (compare.attempt['guess_correct'] case final bool correct)
              Text(
                correct
                    ? 'Correct guess'
                    : 'Your guess differed from the saved pattern.',
              ),
            if (compare.attempt['guess_before_hint'] == false)
              const Text('Guess recorded after a hint.'),
            const SizedBox(height: 12),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: _codeCard(
                    'Previous solution',
                    compare.prior?['code'] as String?,
                  ),
                ),
                Expanded(
                  child: _codeCard(
                    'This attempt',
                    compare.attempt['code'] as String?,
                  ),
                ),
              ],
            ),
            if (nonEmpty(compare.prior?['notes']) case final notes?)
              ListTile(
                title: const Text('Previous notes'),
                subtitle: Text(notes),
              ),
            for (final mistake
                in (compare.prior?['mistakes'] as List? ?? []).cast<Record>())
              ListTile(
                title: Text(mistake['text'] as String),
                subtitle: Text(mistake['category'] as String),
              ),
            const SizedBox(height: 8),
            Text(
              'How confident are you?',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            Wrap(
              spacing: 8,
              children: [
                for (var value = 1; value <= 5; value++)
                  ChoiceChip(
                    label: Text('$value'),
                    selected: compare.attempt['confidence'] == value,
                    onSelected: busy
                        ? null
                        : (_) => _run(
                            () => practice.store.editAttempt({
                              ...compare.attempt,
                              'confidence': value,
                            }),
                          ),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _codeCard(String title, String? code) => NeobrutalistBox(
    badge: title,
    tone: 'neutral',
    shadowOffset: 3,
    margin: const EdgeInsets.only(right: 6, bottom: 12),
    child: SelectableText(
      nonEmpty(code) ?? 'No code saved',
      style: const TextStyle(fontFamily: 'monospace'),
    ),
  );
}

class DailySettingsPage extends StatefulWidget {
  const DailySettingsPage({super.key, required this.practice});
  final DailyPractice practice;

  @override
  State<DailySettingsPage> createState() => _DailySettingsPageState();
}

class _DailySettingsPageState extends State<DailySettingsPage> {
  DailyPractice get practice => widget.practice;
  bool requestingPermission = false;

  Future<void> _save(Record patch) async {
    try {
      await practice.configure(patch);
      if (mounted) setState(() {});
    } catch (error) {
      if (mounted) notice(context, error.toString());
    }
  }

  Future<void> _toggleReminders(bool enabled) async {
    if (!enabled) {
      await _save({'reminders_enabled': false});
      return;
    }
    setState(() => requestingPermission = true);
    try {
      final granted = await platform.invokeMethod<bool>(
        'requestNotificationPermission',
      );
      if (!mounted) return;
      if (granted == true) {
        await _save({'reminders_enabled': true});
      } else {
        notice(
          context,
          'Allow Pattern Studio notifications in Android Settings, then try again.',
        );
      }
    } catch (_) {
      if (mounted)
        notice(context, 'Could not request notification permission.');
    } finally {
      if (mounted) setState(() => requestingPermission = false);
    }
  }

  Widget _reminderTime(String label, String setting) {
    final minute = practice.settings[setting] as int;
    final time = TimeOfDay(hour: minute ~/ 60, minute: minute % 60);
    return ListTile(
      contentPadding: EdgeInsets.zero,
      title: Text(label),
      trailing: Text(time.format(context)),
      onTap: () async {
        final value = await showTimePicker(context: context, initialTime: time);
        if (value != null && mounted) {
          await _save({setting: value.hour * 60 + value.minute});
        }
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final prefs = practice.settings;
    final eligible = practice.store.subpatterns.where(eligibleForPatternOfDay);
    final focus = prefs['focus_node'] as String?;
    final options = <String>{
      for (final row in practice.store.entries('sheet_items')) ...[
        row['section'] as String,
        if (row['subsection'] case final String subsection) subsection,
      ],
    }.toList()..sort();
    final focusTopic = prefs['focus_topic'] as String?;
    return Scaffold(
      appBar: AppBar(title: const Text('Daily practice settings')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const Text('Goal and grace changes apply to new cards.'),
          DropdownButtonFormField<String>(
            initialValue: prefs['goal'] as String,
            decoration: const InputDecoration(labelText: 'Daily goal'),
            items: [
              for (final goal in goalTitles.entries)
                DropdownMenuItem(value: goal.key, child: Text(goal.value)),
            ],
            onChanged: (value) => _save({'goal': value}),
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Three-hour grace window'),
            value: prefs['grace'] as bool,
            onChanged: (value) => _save({'grace': value}),
          ),
          DropdownButtonFormField<int>(
            initialValue: prefs['freezes'] as int,
            decoration: const InputDecoration(
              labelText: 'Weekly streak freezes',
            ),
            items: [
              for (var i = 0; i <= 7; i++)
                DropdownMenuItem(value: i, child: Text('$i')),
            ],
            onChanged: (value) => _save({'freezes': value}),
          ),
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Surprise cooldown'),
            subtitle: Text('${prefs['cooldown']} days'),
            trailing: const Icon(Icons.edit_outlined),
            onTap: () async {
              final text = await askForText(
                context,
                'Surprise cooldown',
                'Days',
                '${prefs['cooldown']}',
              );
              if (text == null || !mounted) return;
              final days = int.tryParse(text);
              if (days == null || days < 0) {
                if (context.mounted) {
                  notice(context, 'Enter zero or more days.');
                }
              } else {
                await _save({'cooldown': days});
              }
            },
          ),
          DropdownButtonFormField<String>(
            initialValue: eligible.any((n) => n['id'] == focus) ? focus : '',
            decoration: const InputDecoration(labelText: 'Pattern focus'),
            isExpanded: true,
            items: [
              const DropdownMenuItem(value: '', child: Text('Automatic')),
              for (final node in eligible)
                DropdownMenuItem(
                  value: node['id'] as String,
                  child: Text(
                    node['name'] as String,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
            ],
            onChanged: (value) => _save({'focus_node': nonEmpty(value)}),
          ),
          DropdownButtonFormField<String>(
            initialValue: options.contains(focusTopic) ? focusTopic : '',
            decoration: const InputDecoration(labelText: 'Sheet topic focus'),
            isExpanded: true,
            items: [
              const DropdownMenuItem(value: '', child: Text('Automatic')),
              for (final topic in options)
                DropdownMenuItem(
                  value: topic,
                  child: Text(topic, overflow: TextOverflow.ellipsis),
                ),
            ],
            onChanged: (value) => _save({'focus_topic': nonEmpty(value)}),
          ),
          const SizedBox(height: 16),
          DropdownButtonFormField<int>(
            initialValue: prefs['revision_weekday'] as int,
            decoration: const InputDecoration(labelText: 'Weekly revision day'),
            items: [
              for (final (index, name) in weekdays.indexed)
                DropdownMenuItem(value: index + 1, child: Text(name)),
            ],
            onChanged: (value) => _save({'revision_weekday': value}),
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Android reminders'),
            subtitle: const Text('Up to one notification per day.'),
            value: prefs['reminders_enabled'] as bool,
            onChanged: requestingPermission ? null : _toggleReminders,
          ),
          if (prefs['reminders_enabled'] == true) ...[
            _reminderTime('Incomplete Daily Card', 'evening_minute'),
            _reminderTime('Weekly revision reminder', 'revision_minute'),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Morning reminder'),
              value: prefs['morning_enabled'] as bool,
              onChanged: (value) => _save({'morning_enabled': value}),
            ),
            if (prefs['morning_enabled'] == true)
              _reminderTime('Morning reminder time', 'morning_minute'),
            _reminderTime('Quiet hours start', 'quiet_start'),
            _reminderTime('Quiet hours end', 'quiet_end'),
          ],
        ],
      ),
    );
  }
}
