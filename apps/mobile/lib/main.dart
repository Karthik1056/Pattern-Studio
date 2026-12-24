import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:forui/forui.dart';

import 'analytics_pages.dart';
import 'daily.dart';
import 'logger.dart';
import 'paste.dart';
import 'practice_pages.dart';
import 'report_book.dart';
import 'sheet_data.dart' show nonEmpty;
import 'sign_in.dart';
import 'store.dart';
import 'studio.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const PatternStudioApp());
}

class PatternStudioApp extends StatefulWidget {
  const PatternStudioApp({super.key, this.testStore});
  final Store? testStore;

  @override
  State<PatternStudioApp> createState() => _PatternStudioAppState();
}

ThemeData _notypeTheme(Brightness brightness) {
  final dark = brightness == Brightness.dark;
  final bg = dark ? const Color(0xFF1A1815) : const Color(0xFFFBF7EE);
  final surface = dark ? const Color(0xFF24211D) : const Color(0xFFFFFCF5);
  final surfaceAlt = dark ? const Color(0xFF2E2A25) : const Color(0xFFEFE7D3);
  final ink = dark ? const Color(0xFFF4EDE0) : const Color(0xFF2A2622);
  final muted = dark ? const Color(0xFFB3A99A) : const Color(0xFF635B50);
  final border = ink;
  final brand = dark ? const Color(0xFF78C7B4) : const Color(0xFF0F5143);
  final borderFocus = brand;
  final accentSoft = dark ? const Color(0xFF163830) : const Color(0xFFC9E8DC);
  final onAccentSoft = dark ? const Color(0xFFA6E0CD) : const Color(0xFF0F5143);
  final blueSoft = dark ? const Color(0xFF1A2F4D) : const Color(0xFFCFE2FA);
  final onBlueSoft = dark ? const Color(0xFFA7CCF8) : const Color(0xFF1D4B8F);

  final scheme = ColorScheme(
    brightness: brightness,
    primary: ink,
    onPrimary: bg,
    primaryContainer: accentSoft,
    onPrimaryContainer: onAccentSoft,
    secondary: brand,
    onSecondary: bg,
    secondaryContainer: blueSoft,
    onSecondaryContainer: onBlueSoft,
    tertiary: brand,
    onTertiary: bg,
    error: dark ? const Color(0xFFF87171) : const Color(0xFFB43333),
    onError: const Color(0xFFFFFFFF),
    errorContainer: dark ? const Color(0xFF421E1E) : const Color(0xFFFAD2D2),
    onErrorContainer: dark ? const Color(0xFFFCA5A5) : const Color(0xFF942626),
    surface: bg,
    onSurface: ink,
    surfaceContainerLowest: bg,
    surfaceContainerLow: surface,
    surfaceContainer: surface,
    surfaceContainerHigh: surfaceAlt,
    surfaceContainerHighest: surfaceAlt,
    onSurfaceVariant: muted,
    outline: border,
    outlineVariant: border,
  );

  final baseText = ThemeData(
    brightness: brightness,
  ).textTheme.apply(fontFamily: 'PatrickHand');
  final textTheme = baseText.copyWith(
    headlineSmall: baseText.headlineSmall?.copyWith(
      fontFamily: 'PatrickHand',
      color: brand,
      fontWeight: FontWeight.w700,
      fontSize: 27,
    ),
    titleLarge: baseText.titleLarge?.copyWith(
      fontFamily: 'PatrickHand',
      color: ink,
      fontWeight: FontWeight.w700,
      fontSize: 23,
    ),
    titleMedium: baseText.titleMedium?.copyWith(
      fontFamily: 'PatrickHand',
      color: ink,
      fontWeight: FontWeight.w600,
      fontSize: 18.5,
    ),
    titleSmall: baseText.titleSmall?.copyWith(
      fontFamily: 'PatrickHand',
      color: muted,
      fontWeight: FontWeight.w600,
      fontSize: 15,
    ),
    bodyMedium: baseText.bodyMedium?.copyWith(
      fontFamily: 'PatrickHand',
      color: ink,
      fontSize: 15.5,
    ),
    labelMedium: baseText.labelMedium?.copyWith(
      fontFamily: 'PatrickHand',
      color: muted,
      fontSize: 13.5,
    ),
    labelSmall: baseText.labelSmall?.copyWith(
      fontFamily: 'PatrickHand',
      color: muted,
      fontSize: 12.5,
    ),
  );

  return ThemeData(
    useMaterial3: true,
    fontFamily: 'PatrickHand',
    colorScheme: scheme,
    textTheme: textTheme,
    scaffoldBackgroundColor: bg,
    appBarTheme: AppBarTheme(
      backgroundColor: bg,
      foregroundColor: ink,
      elevation: 0,
      scrolledUnderElevation: 0,
      surfaceTintColor: Colors.transparent,
      titleTextStyle: TextStyle(
        fontFamily: 'PatrickHand',
        color: brand,
        fontSize: 26,
        fontWeight: FontWeight.w700,
      ),
    ),
    cardTheme: CardThemeData(
      color: surface,
      elevation: 0,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(10),
        side: BorderSide(color: border, width: 2),
      ),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: surface,
      elevation: 0,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: border, width: 2),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: ink,
        foregroundColor: surface,
        elevation: 0,
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 11),
        side: BorderSide(color: ink, width: 1.8),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(9)),
        textStyle: const TextStyle(
          fontFamily: 'PatrickHand',
          fontSize: 15.5,
          fontWeight: FontWeight.w700,
        ),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        backgroundColor: surface,
        foregroundColor: ink,
        side: BorderSide(color: border, width: 1.8),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(9)),
        textStyle: const TextStyle(
          fontFamily: 'PatrickHand',
          fontSize: 15.5,
          fontWeight: FontWeight.w600,
        ),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: brand,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(9)),
        textStyle: const TextStyle(
          fontFamily: 'PatrickHand',
          fontSize: 15.5,
          fontWeight: FontWeight.w700,
        ),
      ),
    ),
    chipTheme: ChipThemeData(
      backgroundColor: surface,
      selectedColor: accentSoft,
      side: BorderSide(color: border, width: 1.5),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      labelStyle: TextStyle(
        fontFamily: 'PatrickHand',
        color: ink,
        fontSize: 14,
        fontWeight: FontWeight.w600,
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: surface,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: BorderSide(color: border, width: 2),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: BorderSide(color: border, width: 2),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: BorderSide(color: borderFocus, width: 2),
      ),
    ),
    progressIndicatorTheme: ProgressIndicatorThemeData(
      color: brand,
      linearTrackColor: surfaceAlt,
      borderRadius: BorderRadius.circular(999),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: bg,
      surfaceTintColor: Colors.transparent,
      indicatorColor: accentSoft,
      elevation: 0,
      labelTextStyle: WidgetStateProperty.resolveWith(
        (states) => TextStyle(
          fontFamily: 'PatrickHand',
          fontSize: 13.5,
          fontWeight: states.contains(WidgetState.selected)
              ? FontWeight.w700
              : FontWeight.w500,
          color: states.contains(WidgetState.selected) ? brand : muted,
        ),
      ),
    ),
    dividerTheme: DividerThemeData(color: border, thickness: 1.5),
  );
}

class _PatternStudioAppState extends State<PatternStudioApp> {
  late Future<Store?> database = widget.testStore == null
      ? _loadSignedInStore()
      : Future.value(widget.testStore);
  bool retrying = false;

  Future<Store?> _loadSignedInStore() async {
    if (await platform.invokeMethod<bool>('accountStatus') != true) return null;
    try {
      return await Store.load();
    } on PlatformException catch (error) {
      if (error.code == 'unauthorized') return null;
      rethrow;
    }
  }

  void _retryLoad() {
    if (retrying) return;
    setState(() {
      retrying = true;
      database = _loadSignedInStore().whenComplete(() {
        if (mounted) setState(() => retrying = false);
      });
    });
  }

  void _signOut() {
    setState(() {
      database = platform
          .invokeMethod<void>('signOut')
          .then<Store?>(
            (_) => null,
            onError: (Object _) => _loadSignedInStore(),
          );
    });
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<Store?>(
    future: database,
    builder: (context, snapshot) => MaterialApp(
      title: 'Pattern Studio',
      debugShowCheckedModeBanner: false,
      theme: _notypeTheme(Brightness.light),
      themeMode: ThemeMode.light,
      home: snapshot.connectionState != ConnectionState.done
          ? const Scaffold(body: Center(child: CircularProgressIndicator()))
          : snapshot.hasData
          ? Home(
              key: ObjectKey(snapshot.data),
              store: snapshot.data!,
              onPreferencesChanged: () => setState(() {}),
              onSignOut: widget.testStore == null ? _signOut : null,
            )
          : !snapshot.hasError
          ? SignInPage(onSignedIn: _retryLoad)
          : Scaffold(
              body: Center(
                child: snapshot.hasError
                    ? Padding(
                        padding: const EdgeInsets.all(24),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Text(
                              'Connect to your backend to load your practice data. An internet connection is required.',
                              textAlign: TextAlign.center,
                            ),
                            const SizedBox(height: 8),
                            Text(
                              '${snapshot.error}',
                              textAlign: TextAlign.center,
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                            const SizedBox(height: 12),
                            TextButton(
                              onPressed: retrying ? null : _retryLoad,
                              child: const Text('Retry'),
                            ),
                            Builder(
                              builder: (connectionContext) => FilledButton(
                                onPressed: retrying
                                    ? null
                                    : () async {
                                        await configureGeneration(
                                          connectionContext,
                                          GenerationConfig(),
                                        );
                                        if (mounted) _retryLoad();
                                      },
                                child: const Text('Connection settings'),
                              ),
                            ),
                          ],
                        ),
                      )
                    : const CircularProgressIndicator(),
              ),
            ),
    ),
  );
}

class Home extends StatefulWidget {
  const Home({
    super.key,
    required this.store,
    this.onPreferencesChanged,
    this.onSignOut,
  });
  final Store store;
  final VoidCallback? onPreferencesChanged;
  final VoidCallback? onSignOut;

  @override
  State<Home> createState() => _HomeState();
}

class _AnimatedTabStack extends StatefulWidget {
  const _AnimatedTabStack({required this.index, required this.children});

  final int index;
  final List<Widget> children;

  @override
  State<_AnimatedTabStack> createState() => _AnimatedTabStackState();
}

class _AnimatedTabStackState extends State<_AnimatedTabStack>
    with SingleTickerProviderStateMixin {
  static const _easeOut = Cubic(0.23, 1, 0.32, 1);
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 180),
    value: 1,
  );
  late final Animation<double> _opacity = CurvedAnimation(
    parent: _controller,
    curve: _easeOut,
  );
  late final Animation<double> _scale = Tween<double>(
    begin: 0.985,
    end: 1.0,
  ).animate(CurvedAnimation(parent: _controller, curve: _easeOut));

  @override
  void didUpdateWidget(covariant _AnimatedTabStack oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.index != widget.index) {
      if (MediaQuery.disableAnimationsOf(context)) {
        _controller.value = 1;
      } else {
        _controller.forward(from: 0);
      }
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final stack = IndexedStack(index: widget.index, children: widget.children);
    if (MediaQuery.disableAnimationsOf(context)) return stack;
    return FadeTransition(
      opacity: _opacity,
      child: ScaleTransition(scale: _scale, child: stack),
    );
  }
}

class _HomeState extends State<Home> {
  int tab = 0;
  final config = GenerationConfig();
  late final practice = DailyPractice(widget.store);
  late final reports = ReportBook(widget.store);
  late final AppLifecycleListener reportLifecycle;
  late final Timer reportCheck;

  @override
  void initState() {
    super.initState();
    reportLifecycle = AppLifecycleListener(onResume: _refreshReport);
    reportCheck = Timer.periodic(
      const Duration(minutes: 1),
      (_) => _refreshReport(),
    );
    unawaited(_refreshReport());
  }

  Future<void> _refreshReport() async {
    try {
      await reports.ensureLatest();
    } catch (error) {
      debugPrint('Weekly report could not be saved: $error');
    }
  }

  @override
  void dispose() {
    reportCheck.cancel();
    reportLifecycle.dispose();
    super.dispose();
  }

  Future<void> _history() async {
    await Navigator.push<void>(
      context,
      MaterialPageRoute(
        builder: (_) => Scaffold(
          appBar: AppBar(title: const Text('Practice history')),
          body: History(store: widget.store),
        ),
      ),
    );
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: AnimatedSwitcher(
        duration: MediaQuery.disableAnimationsOf(context)
            ? Duration.zero
            : const Duration(milliseconds: 160),
        switchInCurve: const Cubic(0.23, 1, 0.32, 1),
        switchOutCurve: const Cubic(0.23, 1, 0.32, 1),
        layoutBuilder: (currentChild, previousChildren) => Stack(
          alignment: Alignment.centerLeft,
          children: [...previousChildren, ?currentChild],
        ),
        child: Text(
          [
            'Daily Card',
            'Pattern Library',
            'Sheets',
            'Paste a solution',
            'Settings',
          ][tab],
          key: ValueKey(tab),
        ),
      ),
      actions: [
        if (widget.onSignOut != null)
          IconButton(
            tooltip: 'Sign out',
            icon: const Icon(Icons.logout),
            onPressed: widget.onSignOut,
          ),
        IconButton(
          tooltip: 'Analytics',
          icon: const Icon(Icons.bar_chart_outlined),
          onPressed: () => Navigator.push<void>(
            context,
            MaterialPageRoute(
              builder: (_) => AnalyticsPage(book: reports, practice: practice),
            ),
          ),
        ),
        IconButton(
          tooltip: 'Practice history',
          onPressed: _history,
          icon: const Icon(Icons.history),
        ),
      ],
    ),
    body: _AnimatedTabStack(
      index: tab,
      children: [
        TodayPage(
          practice: practice,
          generation: config,
          onLog: () => setState(() => tab = 3),
          onSheets: () => setState(() => tab = 2),
        ),
        Library(store: widget.store, config: config),
        SheetsPage(practice: practice),
        Logger(store: widget.store, onSaved: _history, hosted: config),
        Settings(
          store: widget.store,
          config: config,
          onRestore: () {
            setState(() {});
            widget.onPreferencesChanged?.call();
          },
          practice: practice,
        ),
      ],
    ),
    bottomNavigationBar: Builder(
      builder: (context) {
        final scheme = Theme.of(context).colorScheme;
        final fTheme = FTheme.neutral.light.touch;
        final fStyle = fTheme.style;
        return FTheme(
          data: fTheme,
          child: FBottomNavigationBar(
            index: tab,
            onChange: (index) => setState(() => tab = index),
            style: FBottomNavigationBarStyle(
              decoration: BoxDecoration(
                color: scheme.surface,
                border: Border(
                  top: BorderSide(color: scheme.onSurface, width: 2),
                ),
              ),
              itemStyle: FBottomNavigationBarItemStyle(
                iconStyle:
                    FVariants<
                      FTappableVariantConstraint,
                      FTappableVariant,
                      IconThemeData,
                      IconThemeDataDelta
                    >.from(
                      IconThemeData(color: scheme.onSurfaceVariant, size: 23),
                      variants: {
                        [FTappableVariant.selected]: IconThemeDataDelta.delta(
                          color: scheme.secondary,
                        ),
                      },
                    ),
                textStyle:
                    FVariants<
                      FTappableVariantConstraint,
                      FTappableVariant,
                      TextStyle,
                      TextStyleDelta
                    >.from(
                      TextStyle(
                        fontFamily: 'PatrickHand',
                        fontSize: 13.5,
                        color: scheme.onSurfaceVariant,
                      ),
                      variants: {
                        [FTappableVariant.selected]: TextStyleDelta.delta(
                          fontWeight: FontWeight.w700,
                          color: scheme.secondary,
                        ),
                      },
                    ),
                tappableStyle: fStyle.tappableStyle,
                focusedOutlineStyle: fStyle.focusedOutlineStyle,
              ),
            ),
            children: const [
              FBottomNavigationBarItem(
                icon: Icon(Icons.today_outlined),
                label: Text('Today'),
              ),
              FBottomNavigationBarItem(
                icon: Icon(Icons.grid_view_outlined),
                label: Text('Library'),
              ),
              FBottomNavigationBarItem(
                icon: Icon(Icons.checklist),
                label: Text('Sheets'),
              ),
              FBottomNavigationBarItem(
                icon: Icon(Icons.edit_note),
                label: Text('Log'),
              ),
              FBottomNavigationBarItem(
                icon: Icon(Icons.settings_outlined),
                label: Text('Settings'),
              ),
            ],
          ),
        );
      },
    ),
  );
}

class Library extends StatefulWidget {
  const Library({super.key, required this.store, required this.config});
  final Store store;
  final GenerationConfig config;

  @override
  State<Library> createState() => _LibraryState();
}

Map<String, double> _libraryStrength(Store store) => {
  for (final row in ReportBook(store).analytics().strength.rows)
    if (row['strength'] case final double score)
      row['node_id'] as String: score,
};

const _roadmapStages = <({int number, String name, List<String> patterns})>[
  (
    number: 1,
    name: 'Foundations',
    patterns: ['FND.CX', 'FND.BF', 'FND.SIM', 'FND.TST', 'FND.LNG'],
  ),
  (
    number: 2,
    name: 'Arrays, hashing & sorting',
    patterns: ['ARR.AH', 'ARR.SO', 'ARR.MX', 'STR.BS', 'MAT.IN'],
  ),
  (
    number: 3,
    name: 'Pointers, windows & prefix sums',
    patterns: ['ARR.TP', 'ARR.PS', 'ARR.SW', 'ARR.KD', 'ARR.CS', 'STR.AN'],
  ),
  (
    number: 4,
    name: 'Binary search, stacks & recursion',
    patterns: [
      'SRC.BS',
      'ARR.ST',
      'ARR.QD',
      'ARR.MS',
      'FND.PRF',
      'SRC.BT',
      'MAT.BT',
    ],
  ),
  (
    number: 5,
    name: 'Linked lists, intervals, greedy & heaps',
    patterns: ['DS.LL', 'ARR.FS', 'SRC.IV', 'SRC.GR', 'DS.HP', 'DS.HS'],
  ),
  (
    number: 6,
    name: 'Trees, tries & divide & conquer',
    patterns: ['DS.TR', 'DS.BST', 'DS.TRIE', 'SRC.DC'],
  ),
  (
    number: 7,
    name: 'Graph basics',
    patterns: ['GRA.RP', 'GRA.DF', 'GRA.BF', 'GRA.TS', 'DS.UF', 'GRA.BP'],
  ),
  (
    number: 8,
    name: 'Dynamic programming core',
    patterns: [
      'DP.TD',
      'DP.LN',
      'DP.GD',
      'DP.KN',
      'DP.SQ',
      'DP.LS',
      'DP.ST',
      'DP.CT',
      'DP.PT',
      'DP.IN',
      'DP.TR',
      'DP.SO',
    ],
  ),
  (
    number: 9,
    name: 'Intermediate graphs, strings & math',
    patterns: [
      'GRA.SP',
      'GRA.MS',
      'STR.PL',
      'STR.GR',
      'STR.SQ',
      'STR.MT',
      'STR.RP',
      'MAT.NT',
      'MAT.CB',
      'MAT.EX',
      'MAT.PR',
      'DS.OR',
      'DS.SD',
    ],
  ),
  (
    number: 10,
    name: 'Advanced DP',
    patterns: [
      'DP.BM',
      'DP.DG',
      'DP.CN',
      'DP.PB',
      'DP.GM',
      'DP.DAG',
      'DP.DG2',
      'DP.OP',
    ],
  ),
  (
    number: 11,
    name: 'Advanced graphs',
    patterns: [
      'GRA.CN',
      'GRA.EU',
      'GRA.FG',
      'GRA.TA',
      'GRA.FL',
      'GRA.GM',
      'GRA.SPC',
    ],
  ),
  (
    number: 12,
    name: 'Range queries & offline',
    patterns: [
      'QRY.RQ',
      'QRY.BT',
      'QRY.SG',
      'QRY.LS',
      'QRY.SQ',
      'QRY.OF',
      'QRY.HD',
    ],
  ),
  (
    number: 13,
    name: 'Advanced strings, math & search',
    patterns: [
      'SRC.TS',
      'MAT.SC',
      'MAT.GT',
      'MAT.CN',
      'SRC.BF',
      'STR.HS',
      'MAT.GE',
      'MAT.NM',
      'STR.SF',
    ],
  ),
  (
    number: 14,
    name: 'Optional tracks',
    patterns: ['TRK.SQ', 'TRK.CC', 'TRK.SH', 'TRK.JS', 'TRK.PD', 'TRK.IN'],
  ),
];

String _tierLabel(int? tier) {
  final value = tier ?? 2;
  if (value <= 1) return 'Basic';
  if (value >= 4) return 'Pro';
  return 'Core';
}

class _LibraryState extends State<Library> {
  static const _searchPageSize = 30;
  String query = '';
  String? levelFilter;
  bool hidePro = true;
  bool showAdvanced = false;
  bool optional = false;
  int searchLimit = _searchPageSize;
  late Map<String, double> strength = _libraryStrength(widget.store);

  @override
  void didUpdateWidget(Library oldWidget) {
    super.didUpdateWidget(oldWidget);
    strength = _libraryStrength(widget.store);
  }

  List<Record> _subpatternsFor(String patternId) =>
      widget.store.childrenOf(patternId, kind: 'subpattern');

  bool _isStarted(String subId) => widget.store.status(subId) != 'Not started';

  Record? _nodeById(String id) => widget.store.nodeById(id);

  Widget _statBox(BuildContext context, String label, int done, int total) {
    final scheme = Theme.of(context).colorScheme;
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
              color: scheme.onSurfaceVariant,
              fontWeight: FontWeight.w500,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            '$done / $total',
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w700,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }

  Widget _stageCard(
    BuildContext context,
    ({int number, String name, List<String> patterns}) stage,
  ) {
    final scheme = Theme.of(context).colorScheme;
    final resolved = [
      for (final id in stage.patterns)
        if (_nodeById(id) case final node?)
          if (!hidePro || _tierLabel(node['tier'] as int?) != 'Pro')
            if (levelFilter == null ||
                _tierLabel(node['tier'] as int?) == levelFilter)
              node,
    ];
    if (resolved.isEmpty) return const SizedBox.shrink();
    final subs = resolved
        .expand((p) => _subpatternsFor(p['id'] as String))
        .toList();
    final done = subs.where((s) => _isStarted(s['id'] as String)).length;
    final total = subs.length;
    final ratio = total == 0 ? 0.0 : done / total;
    return SketchSurface(
      margin: const EdgeInsets.only(bottom: 12),
      shadowOffset: 3,
      seed: stage.number * 31,
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(8),
        clipBehavior: Clip.antiAlias,
        child: Theme(
          data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
          child: ExpansionTile(
            key: PageStorageKey('stage_${stage.number}'),
            tilePadding: const EdgeInsets.symmetric(
              horizontal: 14,
              vertical: 4,
            ),
            childrenPadding: const EdgeInsets.fromLTRB(10, 0, 10, 10),
            leading: Container(
              width: 34,
              height: 34,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: scheme.primaryContainer,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: scheme.onSurface, width: 1.5),
              ),
              child: Text(
                stage.number.toString().padLeft(2, '0'),
                style: TextStyle(
                  color: scheme.onPrimaryContainer,
                  fontWeight: FontWeight.w700,
                  fontSize: 13.5,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ),
            title: Text(
              stage.name,
              style: Theme.of(
                context,
              ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
            ),
            subtitle: Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${resolved.length} modules Â· $done / $total started',
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                  const SizedBox(height: 5),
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
            ),
            children: [
              for (final pat in resolved)
                Builder(
                  builder: (context) {
                    final pid = pat['id'] as String;
                    final pSubs = _subpatternsFor(pid);
                    final pDone = pSubs
                        .where((s) => _isStarted(s['id'] as String))
                        .length;
                    final lbl = _tierLabel(pat['tier'] as int?);
                    return ListTile(
                      dense: true,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                      title: Text(pat['name'] as String),
                      subtitle: Text(
                        '$lbl Â· $pDone / ${pSubs.length}',
                        style: const TextStyle(
                          fontFeatures: [FontFeature.tabularFigures()],
                        ),
                      ),
                      trailing: const Icon(Icons.chevron_right, size: 18),
                      onTap: () async {
                        await Navigator.push<void>(
                          context,
                          MaterialPageRoute(
                            builder: (_) => NodePage(
                              store: widget.store,
                              id: pid,
                              config: widget.config,
                            ),
                          ),
                        );
                        if (mounted) {
                          setState(
                            () => strength = _libraryStrength(widget.store),
                          );
                        }
                      },
                    );
                  },
                ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final filtered = query.trim().isNotEmpty || levelFilter != null;
    final coreSubs = widget.store.nodes
        .where((n) => n['kind'] == 'subpattern' && n['track'] == 'core')
        .toList();
    final totalDone = coreSubs
        .where((s) => _isStarted(s['id'] as String))
        .length;
    final totalRatio = coreSubs.isEmpty ? 0.0 : totalDone / coreSubs.length;
    final byLevel = {
      for (final lbl in ['Basic', 'Core', 'Pro'])
        lbl: (
          done: coreSubs
              .where(
                (s) =>
                    _tierLabel(s['tier'] as int?) == lbl &&
                    _isStarted(s['id'] as String),
              )
              .length,
          total: coreSubs
              .where((s) => _tierLabel(s['tier'] as int?) == lbl)
              .length,
        ),
    };

    final searchOptions = query.trim().isNotEmpty
        ? widget.store.search(query)
        : widget.store.nodes;
    final searchNodes = filtered
        ? searchOptions
              .where(
                (node) =>
                    (optional || node['track'] == 'core') &&
                    (levelFilter == null ||
                        _tierLabel(node['tier'] as int?) == levelFilter) &&
                    (!hidePro || _tierLabel(node['tier'] as int?) != 'Pro'),
              )
              .toList()
        : const <Record>[];

    final coreStages = _roadmapStages.where((s) => s.number <= 9).toList();
    final advStages = _roadmapStages
        .where((s) => s.number >= 10 && s.number <= 13)
        .toList();
    final optStage = _roadmapStages.firstWhere((s) => s.number == 14);

    final shownSearchCount = searchNodes.length < searchLimit
        ? searchNodes.length
        : searchLimit;
    final hasMoreSearch = searchNodes.length > shownSearchCount;
    final stageWidgets = [
      for (final stage in coreStages) _stageCard(context, stage),
      if (!hidePro) ...[
        TextButton.icon(
          onPressed: () => setState(() => showAdvanced = !showAdvanced),
          icon: Icon(
            showAdvanced
                ? Icons.keyboard_arrow_down
                : Icons.keyboard_arrow_right,
          ),
          label: const Text('Advanced (Stages 10–13)'),
        ),
        if (showAdvanced)
          for (final stage in advStages) _stageCard(context, stage),
      ],
      if (optional) _stageCard(context, optStage),
    ];

    return CustomScrollView(
      key: const PageStorageKey('library'),
      slivers: [
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(16, 12, 20, 0),
          sliver: SliverToBoxAdapter(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SketchSurface(
                  shadowOffset: 4,
                  seed: 91,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.baseline,
                          textBaseline: TextBaseline.alphabetic,
                          children: [
                            Text(
                              '$totalDone / ${coreSubs.length}',
                              style: Theme.of(context).textTheme.headlineSmall
                                  ?.copyWith(
                                    fontFeatures: const [
                                      FontFeature.tabularFigures(),
                                    ],
                                  ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                'started',
                                style: Theme.of(context).textTheme.bodyMedium
                                    ?.copyWith(color: scheme.onSurfaceVariant),
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: scheme.primaryContainer,
                                borderRadius: BorderRadius.circular(6),
                                border: Border.all(
                                  color: scheme.onSurface,
                                  width: 1.5,
                                ),
                              ),
                              child: Text(
                                '${(totalRatio * 100).round()}%',
                                style: Theme.of(context).textTheme.labelMedium
                                    ?.copyWith(
                                      color: scheme.onPrimaryContainer,
                                      fontWeight: FontWeight.w700,
                                      fontFeatures: const [
                                        FontFeature.tabularFigures(),
                                      ],
                                    ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(999),
                          child: LinearProgressIndicator(
                            value: totalRatio,
                            minHeight: 6,
                            color: scheme.secondary,
                            backgroundColor: scheme.outlineVariant.withValues(
                              alpha: 0.45,
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            _statBox(
                              context,
                              'Basic',
                              byLevel['Basic']!.done,
                              byLevel['Basic']!.total,
                            ),
                            Container(
                              width: 1,
                              height: 30,
                              margin: const EdgeInsets.symmetric(
                                horizontal: 12,
                              ),
                              color: scheme.outlineVariant,
                            ),
                            _statBox(
                              context,
                              'Core',
                              byLevel['Core']!.done,
                              byLevel['Core']!.total,
                            ),
                            Container(
                              width: 1,
                              height: 30,
                              margin: const EdgeInsets.symmetric(
                                horizontal: 12,
                              ),
                              color: scheme.outlineVariant,
                            ),
                            _statBox(
                              context,
                              'Pro',
                              byLevel['Pro']!.done,
                              byLevel['Pro']!.total,
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  onChanged: (value) => setState(() {
                    query = value;
                    searchLimit = _searchPageSize;
                  }),
                  decoration: const InputDecoration(
                    labelText: 'Search patterns or clues',
                    prefixIcon: Icon(Icons.search),
                  ),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    ChoiceChip(
                      label: const Text('All'),
                      selected: levelFilter == null,
                      onSelected: (_) => setState(() {
                        levelFilter = null;
                        searchLimit = _searchPageSize;
                      }),
                    ),
                    ChoiceChip(
                      label: const Text('Basic'),
                      selected: levelFilter == 'Basic',
                      onSelected: (_) => setState(() {
                        levelFilter = 'Basic';
                        searchLimit = _searchPageSize;
                      }),
                    ),
                    ChoiceChip(
                      label: const Text('Core'),
                      selected: levelFilter == 'Core',
                      onSelected: (_) => setState(() {
                        levelFilter = 'Core';
                        searchLimit = _searchPageSize;
                      }),
                    ),
                    if (!hidePro)
                      ChoiceChip(
                        label: const Text('Pro'),
                        selected: levelFilter == 'Pro',
                        onSelected: (_) => setState(() {
                          levelFilter = 'Pro';
                          searchLimit = _searchPageSize;
                        }),
                      ),
                    FilterChip(
                      label: const Text('Hide Pro'),
                      selected: hidePro,
                      onSelected: (value) => setState(() {
                        hidePro = value;
                        if (hidePro && levelFilter == 'Pro') levelFilter = null;
                        searchLimit = _searchPageSize;
                      }),
                    ),
                    FilterChip(
                      label: const Text('Optional'),
                      selected: optional,
                      onSelected: (value) => setState(() {
                        optional = value;
                        searchLimit = _searchPageSize;
                      }),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
              ],
            ),
          ),
        ),
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(16, 0, 20, 24),
          sliver: filtered
              ? (searchNodes.isEmpty
                    ? const SliverToBoxAdapter(
                        child: ListTile(title: Text('No matches')),
                      )
                    : SliverList.builder(
                        itemCount: shownSearchCount + (hasMoreSearch ? 1 : 0),
                        itemBuilder: (context, index) {
                          if (index == shownSearchCount) {
                            final remaining =
                                searchNodes.length - shownSearchCount;
                            return Padding(
                              padding: const EdgeInsets.only(top: 4),
                              child: OutlinedButton(
                                onPressed: () => setState(
                                  () => searchLimit += _searchPageSize,
                                ),
                                child: Text('Show more ($remaining remaining)'),
                              ),
                            );
                          }
                          final node = searchNodes[index];
                          return NodeTile(
                            store: widget.store,
                            node: node,
                            strength: strength[node['id']],
                            config: widget.config,
                            onReturn: () => setState(
                              () => strength = _libraryStrength(widget.store),
                            ),
                          );
                        },
                      ))
              : SliverList.builder(
                  itemCount: stageWidgets.length,
                  itemBuilder: (context, index) => stageWidgets[index],
                ),
        ),
      ],
    );
  }
}

class NodeTile extends StatelessWidget {
  const NodeTile({
    super.key,
    required this.store,
    required this.node,
    required this.config,
    required this.onReturn,
    this.strength,
  });
  final Store store;
  final Record node;
  final GenerationConfig config;
  final VoidCallback onReturn;
  final double? strength;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final id = node['id'] as String;
    final count = store.childrenOf(id).length;
    final leaf = node['kind'] == 'subpattern';
    final lbl = _tierLabel(node['tier'] as int?);
    return SketchSurface(
      margin: const EdgeInsets.only(bottom: 10),
      shadowOffset: 3,
      seed: id.codeUnits.fold<int>(13, (a, b) => a + b),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(8),
        clipBehavior: Clip.antiAlias,
        child: ListTile(
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 14,
            vertical: 6,
          ),
          leading: Icon(
            leaf ? Icons.adjust : Icons.account_tree_outlined,
            color: scheme.secondary,
          ),
          title: Text(node['name'] as String),
          subtitle: Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  leaf
                      ? '$lbl Â· ${store.status(id)}'
                      : '$count ${node['kind'] == 'domain' ? 'patterns' : 'sub-patterns'}',
                ),
                const SizedBox(height: 6),
                ClipRRect(
                  borderRadius: BorderRadius.circular(999),
                  child: LinearProgressIndicator(
                    value: strength ?? 0,
                    minHeight: 4,
                    backgroundColor: scheme.outlineVariant.withValues(
                      alpha: 0.4,
                    ),
                    semanticsLabel: strength == null
                        ? 'Pattern strength, no practice data'
                        : 'Pattern strength',
                  ),
                ),
              ],
            ),
          ),
          trailing: const Icon(Icons.chevron_right),
          onTap: () async {
            await Navigator.push<void>(
              context,
              MaterialPageRoute(
                builder: (_) => leaf
                    ? Studio(store: store, id: id, config: config)
                    : NodePage(store: store, id: id, config: config),
              ),
            );
            onReturn();
          },
        ),
      ),
    );
  }
}

class NodePage extends StatefulWidget {
  const NodePage({
    super.key,
    required this.store,
    required this.id,
    required this.config,
  });
  final Store store;
  final String id;
  final GenerationConfig config;
  @override
  State<NodePage> createState() => _NodePageState();
}

class _NodePageState extends State<NodePage> {
  @override
  Widget build(BuildContext context) {
    final strength = _libraryStrength(widget.store);
    final node = widget.store.nodes.firstWhere(
      (node) => node['id'] == widget.id,
    );
    final children = widget.store.nodes.where(
      (n) => n['parent_id'] == widget.id,
    );
    final covered = widget.store.subpatterns
        .where(
          (n) =>
              (n['parent_id'] == widget.id ||
                  (n['id'] as String).startsWith('${widget.id}.')) &&
              widget.store.status(n['id'] as String) != 'Not started',
        )
        .length;
    return Scaffold(
      appBar: AppBar(
        title: Text(node['name'] as String),
        actions: [
          IconButton(
            tooltip: 'Edit taxonomy node',
            icon: const Icon(Icons.edit_outlined),
            onPressed: () async {
              await Navigator.push<void>(
                context,
                MaterialPageRoute(
                  builder: (_) => NodeEditor(store: widget.store, node: node),
                ),
              );
              if (mounted) setState(() {});
            },
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 20, 24),
        children: [
          NeobrutalistBox(
            badge: node['kind'] == 'pattern' ? 'Pattern' : 'Topic',
            tone: 'teal',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (node['summary'] case final String summary
                    when summary.isNotEmpty) ...[
                  Text(summary, style: Theme.of(context).textTheme.bodyMedium),
                  const SizedBox(height: 8),
                ] else if (node['definition'] != node['name']) ...[
                  Text(node['definition'] as String),
                  const SizedBox(height: 8),
                ],
                Text(
                  '$covered sub-patterns started',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ],
            ),
          ),
          if (node['kind'] == 'pattern') ...[
            if (node['explain_md'] case final String explain
                when explain.isNotEmpty)
              NeobrutalistBox(
                tone: 'neutral',
                shadowOffset: 3,
                padding: EdgeInsets.zero,
                child: Theme(
                  data: Theme.of(
                    context,
                  ).copyWith(dividerColor: Colors.transparent),
                  child: ExpansionTile(
                    title: const Text('How it works'),
                    children: [
                      ListTile(
                        title: Text(explain),
                        subtitle: node['when_not_to_use'] is String
                            ? Padding(
                                padding: const EdgeInsets.only(top: 6),
                                child: Text(
                                  'When not to use: ${node['when_not_to_use']}',
                                ),
                              )
                            : null,
                      ),
                    ],
                  ),
                ),
              ),
          ],
          if (node['kind'] == 'pattern') ...[
            NeobrutalistBox(
              badge: 'Signals',
              tone: 'neutral',
              shadowOffset: 3,
              child: Text((node['signals'] as List).join(' · ')),
            ),
            const NeobrutalistBox(
              badge: 'Recognition routine',
              tone: 'blue',
              shadowOffset: 3,
              child: Text(
                'Write the brute force. Check the data shape and constraints. Look for a forced move or overlapping state. Test your idea on a small example.',
              ),
            ),
          ],
          if (node['kind'] == 'pattern') ...[
            for (final pair
                in widget.store.seed['recognition']['confusable_pairs'] as List)
              if ((pair['nodes'] as List).any(
                (id) =>
                    id == widget.id ||
                    (id as String).startsWith('${widget.id}.'),
              ))
                NeobrutalistBox(
                  tone: 'alert',
                  shadowOffset: 3,
                  padding: EdgeInsets.zero,
                  child: Theme(
                    data: Theme.of(
                      context,
                    ).copyWith(dividerColor: Colors.transparent),
                    child: ExpansionTile(
                      title: Text(pair['pair'] as String),
                      children: [
                        ListTile(title: Text(pair['discriminator'] as String)),
                      ],
                    ),
                  ),
                ),
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Align(
                alignment: Alignment.centerLeft,
                child: OutlinedButton.icon(
                  onPressed: () async {
                    final title = await askForText(
                      context,
                      'Add sub-pattern',
                      'Sub-pattern name',
                      '',
                    );
                    if (title == null || !mounted) return;
                    try {
                      await widget.store.createSubpattern(widget.id, title);
                      if (mounted) setState(() {});
                    } catch (failure) {
                      if (context.mounted) {
                        notice(context, 'Could not add sub-pattern: $failure');
                      }
                    }
                  },
                  icon: const Icon(Icons.add),
                  label: const Text('Add sub-pattern'),
                ),
              ),
            ),
          ],
          for (final child in children)
            NodeTile(
              store: widget.store,
              node: child,
              strength: strength[child['id']],
              config: widget.config,
              onReturn: () {
                if (mounted) setState(() {});
              },
            ),
        ],
      ),
    );
  }
}

class History extends StatefulWidget {
  const History({super.key, required this.store});
  final Store store;

  @override
  State<History> createState() => _HistoryState();
}

class _HistoryState extends State<History> {
  @override
  Widget build(BuildContext context) {
    final attempts = widget.store.entries('attempts').toList()
      ..sort(
        (a, b) =>
            (b['created_at'] as String).compareTo(a['created_at'] as String),
      );
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 20, 24),
      children: [
        if (attempts.isEmpty)
          const NeobrutalistBox(
            badge: 'No attempts yet',
            tone: 'neutral',
            shadowOffset: 3,
            child: Text(
              'Log a solution or start with a practice problem from the library.',
            ),
          ),
        for (final attempt in attempts)
          NeobrutalistBox(
            tone: 'neutral',
            shadowOffset: 3,
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            onTap: () async {
              final problem = widget.store.get(
                'problems',
                attempt['problem_id'] as String,
              );
              if (problem == null) return;
              await Navigator.push<void>(
                context,
                MaterialPageRoute(
                  builder: (_) =>
                      ProblemPage(store: widget.store, problem: problem),
                ),
              );
              if (mounted) setState(() {});
            },
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        widget.store.get(
                                  'problems',
                                  attempt['problem_id'] as String,
                                )?['title']
                                as String? ??
                            'Practice problem',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${attempt['result']} · ${(attempt['created_at'] as String).split('T').first}',
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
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
    );
  }
}

class Settings extends StatelessWidget {
  const Settings({
    super.key,
    required this.store,
    required this.config,
    required this.onRestore,
    required this.practice,
  });
  final Store store;
  final GenerationConfig config;
  final VoidCallback onRestore;
  final DailyPractice practice;

  Future<void> _preference(
    BuildContext context,
    String key,
    Object value,
  ) async {
    try {
      await store.setPreferences({key: value});
      if (context.mounted) onRestore();
    } catch (_) {
      if (context.mounted) notice(context, 'Could not save the setting.');
    }
  }

  @override
  Widget build(BuildContext context) {
    Widget rowBox(
      IconData icon,
      String title, {
      String? subtitle,
      String tone = 'neutral',
      VoidCallback? onTap,
    }) => NeobrutalistBox(
      tone: tone,
      shadowOffset: 3,
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      onTap: onTap,
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: brutalToneColors(context, tone).$1,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(
              icon,
              size: 20,
              color: brutalToneColors(context, tone).$2,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: Theme.of(context).textTheme.titleMedium),
                if (subtitle != null) ...[
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ],
            ),
          ),
          if (onTap != null) const Icon(Icons.chevron_right),
        ],
      ),
    );

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 20, 24),
      children: [
        rowBox(
          Icons.today_outlined,
          'Daily practice',
          tone: 'teal',
          onTap: () => Navigator.push<void>(
            context,
            MaterialPageRoute(
              builder: (_) => DailySettingsPage(practice: practice),
            ),
          ),
        ),
        rowBox(
          Icons.code_outlined,
          'Default solution language',
          subtitle:
              nonEmpty(store.preferences['language']) ?? 'Detect from paste',
          onTap: () async {
            final language = await askForText(
              context,
              'Default solution language',
              'Leave blank to detect from paste',
              store.preferences['language'] as String,
            );
            if (language != null && context.mounted) {
              await _preference(context, 'language', language.trim());
            }
          },
        ),
        NeobrutalistBox(
          tone: 'neutral',
          shadowOffset: 3,
          margin: const EdgeInsets.only(bottom: 12),
          padding: EdgeInsets.zero,
          child: Theme(
            data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
            child: ExpansionTile(
              title: const Text('Metadata sources'),
              children: [
                for (final entry in const {
                  'codeforces': 'Codeforces',
                  'atcoder': 'AtCoder Problems',
                }.entries)
                  SwitchListTile(
                    title: Text(entry.value),
                    value: store.preferences[entry.key] as bool,
                    onChanged: (value) =>
                        _preference(context, entry.key, value),
                  ),
                ListTile(
                  title: const Text('Minimum time between manual refreshes'),
                  trailing: DropdownButton<int>(
                    value: store.preferences['refresh_minutes'] as int,
                    items: [
                      for (final entry in const {
                        1: '1 min',
                        15: '15 min',
                        60: '1 hour',
                        1440: '1 day',
                      }.entries)
                        DropdownMenuItem(
                          value: entry.key,
                          child: Text(entry.value),
                        ),
                    ],
                    onChanged: (value) {
                      if (value != null) {
                        _preference(context, 'refresh_minutes', value);
                      }
                    },
                  ),
                ),
                const ListTile(
                  subtitle: Text(
                    'The proxy applies its own source limits and background refresh schedule.',
                  ),
                ),
              ],
            ),
          ),
        ),
        NeobrutalistBox(
          tone: 'neutral',
          shadowOffset: 3,
          margin: const EdgeInsets.only(bottom: 12),
          padding: EdgeInsets.zero,
          child: Theme(
            data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
            child: ExpansionTile(
              title: const Text('Prompt templates'),
              children: [
                for (final entry in (store.seed['prompts'] as Record).entries)
                  ListTile(
                    title: Text(entry.value['name'] as String),
                    trailing: const Icon(Icons.edit_outlined),
                    onTap: () async {
                      final draft = await askForText(
                        context,
                        'Edit template',
                        'Prompt text',
                        store.prompt(entry.key),
                      );
                      if (draft == null || !context.mounted) return;
                      if (draft.isEmpty) {
                        notice(context, 'Enter prompt text.');
                        return;
                      }
                      try {
                        await store.commit([
                          store.row('prompt_edits', entry.key, {'text': draft}),
                        ]);
                        if (context.mounted) notice(context, 'Template saved');
                      } catch (failure) {
                        if (context.mounted) {
                          notice(context, 'Could not save template: $failure');
                        }
                      }
                    },
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
