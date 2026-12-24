import 'analytics.dart';
import 'paste.dart';
import 'practice_selection.dart';
import 'store.dart';
import 'weekly_report.dart';

class ReportBook {
  ReportBook(this.store, {DateTime Function()? clock})
    : clock = clock ?? DateTime.now;

  final Store store;
  final DateTime Function() clock;

  Analytics analytics() => Analytics(
    asOf: localDay(clock()),
    nodes: store.nodes,
    data: {
      for (final bucket in analyticsBuckets) bucket: store.entries(bucket),
    },
  );

  List<Record> get reports =>
      store.entries('weekly_reports').toList()
        ..sort((a, b) => (b['id'] as String).compareTo(a['id'] as String));

  WeeklyReport recompute(String sunday) =>
      buildWeeklyReport(analytics(), sunday);

  Future<void> ensureLatest() async {
    final sunday = latestReportSunday(clock());
    if (store.get('weekly_reports', sunday) != null) return;
    await store.write(() async {
      if (store.get('weekly_reports', sunday) != null) return;
      final snapshot = recompute(sunday);
      await store.commit([
        store.row('weekly_reports', sunday, snapshot.toRecord()),
      ]);
    });
  }
}
