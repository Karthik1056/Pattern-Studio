import { useMemo } from 'react';
import { BarChart3, ChevronRight, FileText } from 'lucide-react';
import { NeoBox } from '../components/NeoBox';
import { parseReportMarkdown } from '../lib/problemParser';
import { isSolvedResult } from '../lib/roadmap';
import type { AppRoute, Tone } from '../lib/types';
import type { PracticeStore } from '../lib/useStore';

function reportTone(title: string): Tone {
  const lower = title.toLowerCase();
  if (lower.includes('slipped') || lower.includes('mistake') || lower.includes('confusable')) {
    return 'alert';
  }
  if (lower.includes('summary') || lower.includes('improved') || lower.includes('focus')) {
    return 'teal';
  }
  if (
    lower.includes('recognition') ||
    lower.includes('revision') ||
    lower.includes('review') ||
    lower.includes('sheet')
  ) {
    return 'blue';
  }
  return 'neutral';
}

export function AnalyticsPage({
  store,
  navigate,
}: {
  store: PracticeStore;
  navigate: (route: AppRoute) => void;
}) {
  const totalAttempts = store.attempts.length;
  const solvedAttempts = store.attempts.filter((a) => isSolvedResult(a.result)).length;

  const last56 = useMemo(() => {
    const counts = new Map<string, number>();
    for (const a of store.attempts) {
      const day = String(a.local_day ?? String(a.created_at ?? '').slice(0, 10));
      if (day) counts.set(day, (counts.get(day) ?? 0) + 1);
    }
    const days: Array<{ day: string; count: number }> = [];
    const now = new Date();
    for (let i = 55; i >= 0; i--) {
      const d = new Date(now);
      d.setDate(now.getDate() - i);
      const key = `${d.getFullYear()}-${String(d.getMonth() + 1).padStart(2, '0')}-${String(
        d.getDate(),
      ).padStart(2, '0')}`;
      days.push({ day: key, count: counts.get(key) ?? 0 });
    }
    return days;
  }, [store.attempts]);

  const byNode = useMemo(() => {
    const map = new Map<string, number>();
    for (const a of store.attempts) {
      if (a.subpattern_id) map.set(a.subpattern_id, (map.get(a.subpattern_id) ?? 0) + 1);
    }
    return [...map.entries()].sort((a, b) => b[1] - a[1]).slice(0, 10);
  }, [store.attempts]);

  return (
    <div>
      <NeoBox badge="Overview" tone="teal">
        <div className="stat-grid" style={{ marginTop: 0 }}>
          <div className="stat-cell">
            <div className="muted small">Attempts</div>
            <div style={{ fontSize: '1.5rem', fontWeight: 700 }}>{totalAttempts}</div>
          </div>
          <div className="stat-cell">
            <div className="muted small">Solved</div>
            <div style={{ fontSize: '1.5rem', fontWeight: 700 }}>{solvedAttempts}</div>
          </div>
          <div className="stat-cell">
            <div className="muted small">Reports</div>
            <div style={{ fontSize: '1.5rem', fontWeight: 700 }}>{store.reports.length}</div>
          </div>
        </div>
      </NeoBox>

      <NeoBox sm tight onClick={() => navigate({ name: 'reports' })}>
        <div className="row">
          <div className="icon-chip tone-blue">
            <FileText size={19} />
          </div>
          <div className="grow">
            <strong>Weekly reports</strong>
          </div>
          <ChevronRight size={20} />
        </div>
      </NeoBox>

      <NeoBox badge="Activity heatmap" tone="teal" sm>
        <div className="heatmap-grid">
          {Array.from({ length: 8 }).map((_, week) => (
            <div key={week} className="heatmap-col">
              {last56.slice(week * 7, week * 7 + 7).map((cell) => {
                const bg =
                  cell.count === 0
                    ? '#efe7d3'
                    : cell.count === 1
                    ? '#c9e8dc'
                    : cell.count <= 3
                    ? '#69b89f'
                    : '#0f5143';
                return (
                  <div
                    key={cell.day}
                    className="heatmap-cell"
                    style={{ background: bg }}
                    title={`${cell.day}: ${cell.count} attempts`}
                  />
                );
              })}
            </div>
          ))}
        </div>
      </NeoBox>

      <NeoBox badge="Most practiced patterns" tone="neutral" sm>
        {byNode.length === 0 ? (
          <div className="muted">No practice data yet.</div>
        ) : (
          byNode.map(([id, count]) => (
            <div
              key={id}
              className="row"
              style={{ padding: '6px 0', borderBottom: '1px solid rgba(42,38,34,0.18)' }}
            >
              <BarChart3 size={16} className="muted" />
              <span className="grow">{store.nodeById.get(id)?.name ?? id}</span>
              <span className="neo-badge tone-teal">{count}</span>
            </div>
          ))
        )}
      </NeoBox>
    </div>
  );
}

export function ReportsListPage({
  store,
  navigate,
}: {
  store: PracticeStore;
  navigate: (route: AppRoute) => void;
}) {
  return (
    <div>
      {store.reports.length === 0 ? (
        <NeoBox badge="Weekly reports" tone="blue">
          No saved weekly reports yet.
        </NeoBox>
      ) : (
        store.reports.map((report) => (
          <NeoBox
            key={report.id}
            badge="Sunday"
            tone="blue"
            sm
            tight
            onClick={() => navigate({ name: 'report', id: report.id })}
          >
            <div className="row">
              <div className="grow">
                <div style={{ fontWeight: 700, fontSize: '1.1rem' }}>
                  {report.data?.period_start} to {report.data?.period_end}
                </div>
                <div className="muted small">{report.id}</div>
              </div>
              <ChevronRight size={19} />
            </div>
          </NeoBox>
        ))
      )}
    </div>
  );
}

export function ReportDetailPage({
  store,
  id,
}: {
  store: PracticeStore;
  id: string;
}) {
  const report = store.reports.find((r) => r.id === id);
  if (!report) {
    return (
      <NeoBox badge="Not found" tone="alert">
        Report not found.
      </NeoBox>
    );
  }
  const parsed = parseReportMarkdown(String(report.markdown ?? ''));

  return (
    <div>
      {parsed.title && (
        <NeoBox sm tone="neutral" tight>
          <h2 style={{ margin: 0, color: 'var(--brand)', fontSize: '1.45rem' }}>
            {parsed.title}
          </h2>
        </NeoBox>
      )}
      {parsed.sections.map((sec) => (
        <NeoBox key={sec.title} badge={sec.title} tone={reportTone(sec.title)}>
          {sec.lines.length === 0 ? (
            <span className="muted">No entries.</span>
          ) : (
            sec.lines.map((line, i) => (
              <p key={i} style={{ margin: i === 0 ? 0 : '6px 0 0' }}>
                {line}
              </p>
            ))
          )}
        </NeoBox>
      ))}
    </div>
  );
}
