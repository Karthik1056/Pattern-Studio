import { useMemo, useState } from 'react';
import { ChevronRight, Play, Star } from 'lucide-react';
import { NeoBox } from '../components/NeoBox';
import { tierLabel } from '../lib/roadmap';
import type { AppRoute, DataRecord } from '../lib/types';
import type { PracticeStore } from '../lib/useStore';

export function SheetsPage({
  store,
  navigate,
}: {
  store: PracticeStore;
  navigate: (route: AppRoute) => void;
}) {
  return (
    <div>
      {store.sheets.length === 0 ? (
        <NeoBox badge="Sheets" tone="neutral">
          No sheets available yet.
        </NeoBox>
      ) : (
        store.sheets.map((sheet) => {
          const items = store.sheetItems.filter((i) => i.sheet_id === sheet.id);
          const solved = items.filter((i) => store.isProblemSolved(i.problem_id)).length;
          const pct = items.length === 0 ? 0 : Math.round((solved / items.length) * 100);
          return (
            <NeoBox
              key={sheet.id}
              sm
              tight
              onClick={() => navigate({ name: 'sheet', id: sheet.id })}
            >
              <div className="row">
                <div className="grow">
                  <div style={{ fontWeight: 700, fontSize: '1.12rem' }}>{sheet.name}</div>
                  <div className="muted small" style={{ marginBottom: 6 }}>
                    {solved} / {items.length} solved
                  </div>
                  <div className="progress-track" style={{ height: 6 }}>
                    <div className="progress-fill" style={{ width: `${pct}%` }} />
                  </div>
                </div>
                <span className="neo-badge tone-teal">{pct}%</span>
                <ChevronRight size={19} />
              </div>
            </NeoBox>
          );
        })
      )}
    </div>
  );
}

export function SheetDetailPage({
  store,
  id,
  navigate,
}: {
  store: PracticeStore;
  id: string;
  navigate: (route: AppRoute) => void;
}) {
  const [revisionOnly, setRevisionOnly] = useState(false);
  const [hidePatterns, setHidePatterns] = useState(
    Boolean(store.preferences.hide_pattern_names ?? true),
  );
  const sheet = store.sheets.find((s) => s.id === id);
  const starred = useMemo(
    () =>
      new Set<string>(
        Array.isArray(store.preferences.starred_problems)
          ? store.preferences.starred_problems
          : [],
      ),
    [store.preferences.starred_problems],
  );

  if (!sheet) {
    return (
      <NeoBox badge="Not found" tone="alert">
        Sheet not found.
      </NeoBox>
    );
  }

  const allItems = store.sheetItems.filter((i) => i.sheet_id === id);
  const levelOf = (item: DataRecord): 'Basic' | 'Core' | 'Pro' => {
    const override = String(item.level_label ?? '').toLowerCase();
    if (override === 'basic') return 'Basic';
    if (override === 'pro') return 'Pro';
    if (override === 'core') return 'Core';
    const pid = (item.pattern_ids ?? [])[0];
    return tierLabel(pid ? store.nodeById.get(pid)?.tier : 2);
  };

  const totalSolved = allItems.filter((i) => store.isProblemSolved(i.problem_id)).length;
  const pct = allItems.length === 0 ? 0 : Math.round((totalSolved / allItems.length) * 100);
  const counts = { Basic: { s: 0, t: 0 }, Core: { s: 0, t: 0 }, Pro: { s: 0, t: 0 } };
  for (const it of allItems) {
    const lvl = levelOf(it);
    counts[lvl].t++;
    if (store.isProblemSolved(it.problem_id)) counts[lvl].s++;
  }

  const visible = revisionOnly
    ? allItems.filter((i) => starred.has(i.problem_id))
    : allItems;
  const unsolved = allItems.filter((i) => !store.isProblemSolved(i.problem_id));

  const grouped = new Map<string, DataRecord[]>();
  for (const it of visible) {
    const sec = String(it.section ?? 'Problems');
    const list = grouped.get(sec) ?? [];
    list.push(it);
    grouped.set(sec, list);
  }

  return (
    <div>
      <NeoBox>
        <div className="row">
          <div style={{ fontSize: '1.65rem', fontWeight: 700, color: 'var(--brand)' }}>
            {totalSolved} / {allItems.length}
          </div>
          <div className="muted grow">solved</div>
          <span className="neo-badge tone-teal">{pct}%</span>
        </div>
        <div className="progress-track" style={{ marginTop: 10 }}>
          <div className="progress-fill" style={{ width: `${pct}%` }} />
        </div>
        <div className="stat-grid">
          {(['Basic', 'Core', 'Pro'] as const).map((lvl) => (
            <div key={lvl} className="stat-cell">
              <div className="muted small">{lvl}</div>
              <div style={{ fontWeight: 700 }}>
                {counts[lvl].s} / {counts[lvl].t}
              </div>
            </div>
          ))}
        </div>
        {unsolved.length > 0 && (
          <div className="row-wrap" style={{ marginTop: 14 }}>
            <button
              className="btn btn-primary"
              onClick={() => navigate({ name: 'problem', id: unsolved[0].problem_id })}
            >
              Continue
            </button>
            <button
              className="btn btn-outline"
              onClick={() => navigate({ name: 'zen', sheetId: id })}
            >
              <Play size={16} />
              Zen mode
            </button>
          </div>
        )}
      </NeoBox>

      <div className="chip-row" style={{ marginBottom: 14 }}>
        <button
          className={`chip ${!revisionOnly ? 'selected' : ''}`}
          onClick={() => setRevisionOnly(false)}
        >
          All
        </button>
        <button
          className={`chip ${revisionOnly ? 'selected' : ''}`}
          onClick={() => setRevisionOnly(true)}
        >
          Revision
        </button>
        <button
          className={`chip ${hidePatterns ? 'selected' : ''}`}
          onClick={() => setHidePatterns((v) => !v)}
        >
          Hide patterns
        </button>
      </div>

      {[...grouped.entries()].map(([section, rows]) => {
        const sDone = rows.filter((r) => store.isProblemSolved(r.problem_id)).length;
        return (
          <NeoBox
            key={section}
            badge={section}
            tone="blue"
            sm
            tight
            badgeRight={<span className="muted small">{sDone} / {rows.length}</span>}
          >
            <div className="table-scroll">
              <table className="sheet-table">
                <thead>
                  <tr>
                    <th>#</th>
                    <th>Problem</th>
                    <th>Level</th>
                    <th>Pattern</th>
                    <th>Status</th>
                    <th>Star</th>
                  </tr>
                </thead>
                <tbody>
                  {rows.map((item, idx) => {
                    const prob = store.problems[item.problem_id];
                    const solved = store.isProblemSolved(item.problem_id);
                    const lvl = levelOf(item);
                    const patId = (item.pattern_ids ?? [])[0];
                    const patLabel = !patId
                      ? '—'
                      : hidePatterns && !solved
                      ? '?'
                      : store.nodeById.get(patId)?.name ?? patId;
                    const isStar = starred.has(item.problem_id);
                    return (
                      <tr key={item.id}>
                        <td>{idx + 1}</td>
                        <td>
                          <button
                            className="btn btn-ghost"
                            style={{ padding: 0, textAlign: 'left', color: 'var(--ink)' }}
                            onClick={() =>
                              prob && navigate({ name: 'problem', id: prob.id })
                            }
                          >
                            {prob?.title ?? item.problem_id}
                          </button>
                        </td>
                        <td>
                          <span className="neo-badge tone-neutral">{lvl}</span>
                        </td>
                        <td className="muted small">{patLabel}</td>
                        <td>
                          <span
                            className={`neo-badge ${solved ? 'tone-teal' : 'tone-neutral'}`}
                          >
                            {solved ? 'Solved' : 'Todo'}
                          </span>
                        </td>
                        <td>
                          <button
                            className={`star-btn ${isStar ? 'starred' : ''}`}
                            aria-label="Toggle revision star"
                            onClick={() => void store.toggleStar(item.problem_id)}
                          >
                            <Star size={18} fill={isStar ? 'currentColor' : 'none'} />
                          </button>
                        </td>
                      </tr>
                    );
                  })}
                </tbody>
              </table>
            </div>
          </NeoBox>
        );
      })}
    </div>
  );
}

export function ZenSheetPage({
  store,
  sheetId,
  navigate,
}: {
  store: PracticeStore;
  sheetId: string;
  navigate: (route: AppRoute) => void;
}) {
  const [index, setIndex] = useState(0);
  const unsolved = store.sheetItems.filter(
    (i) => i.sheet_id === sheetId && !store.isProblemSolved(i.problem_id),
  );
  if (unsolved.length === 0) {
    return (
      <NeoBox badge="All done" tone="teal">
        Every problem in this sheet is solved.
      </NeoBox>
    );
  }
  const item = unsolved[Math.min(index, unsolved.length - 1)];
  const problem = store.problems[item.problem_id];

  return (
    <NeoBox
      badge={`Zen · ${Math.min(index, unsolved.length - 1) + 1} / ${unsolved.length}`}
      tone="teal"
    >
      <h2 style={{ marginTop: 0 }}>{problem?.title ?? item.problem_id}</h2>
      {problem?.statement && <p className="pre-wrap">{problem.statement}</p>}
      <div className="row-wrap" style={{ marginTop: 16 }}>
        {problem && (
          <button
            className="btn btn-primary"
            onClick={() => navigate({ name: 'problem', id: problem.id })}
          >
            Open & log
          </button>
        )}
        {index + 1 < unsolved.length && (
          <button className="btn btn-outline" onClick={() => setIndex((i) => i + 1)}>
            Next
          </button>
        )}
      </div>
    </NeoBox>
  );
}
