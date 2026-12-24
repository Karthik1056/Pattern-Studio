import { useMemo, useState } from 'react';
import {
  ChevronDown,
  ChevronRight,
  Copy,
  Search,
  Sparkles,
  Target,
  Waypoints,
} from 'lucide-react';
import { NeoBox } from '../components/NeoBox';
import { ROADMAP_STAGES, tierLabel } from '../lib/roadmap';
import type { AppRoute, TaxonomyNode } from '../lib/types';
import type { PracticeStore } from '../lib/useStore';

interface LibraryProps {
  store: PracticeStore;
  navigate: (route: AppRoute) => void;
}

export function LibraryPage({ store, navigate }: LibraryProps) {
  const [query, setQuery] = useState('');
  const [levelFilter, setLevelFilter] = useState<string | null>(null);
  const [hidePro, setHidePro] = useState(true);
  const [optional, setOptional] = useState(false);
  const [showAdvanced, setShowAdvanced] = useState(false);
  const [openStages, setOpenStages] = useState<Set<number>>(new Set([1, 2, 3]));

  const coreSubs = useMemo(
    () => store.subpatterns.filter((n) => n.track === 'core'),
    [store.subpatterns],
  );
  const totalDone = coreSubs.filter((n) => store.statusForNode(n.id) !== 'Not started').length;
  const totalRatio = coreSubs.length === 0 ? 0 : totalDone / coreSubs.length;

  const byLevel = useMemo(() => {
    const out: Record<string, { done: number; total: number }> = {
      Basic: { done: 0, total: 0 },
      Core: { done: 0, total: 0 },
      Pro: { done: 0, total: 0 },
    };
    for (const s of coreSubs) {
      const lbl = tierLabel(s.tier);
      out[lbl].total++;
      if (store.statusForNode(s.id) !== 'Not started') out[lbl].done++;
    }
    return out;
  }, [coreSubs, store]);

  const subsByParent = useMemo(() => {
    const map = new Map<string, TaxonomyNode[]>();
    for (const s of store.subpatterns) {
      if (!s.parent_id) continue;
      const list = map.get(s.parent_id) ?? [];
      list.push(s);
      map.set(s.parent_id, list);
    }
    return map;
  }, [store.subpatterns]);

  const filtered = query.trim().length > 0 || levelFilter !== null;
  const searchNodes = useMemo(() => {
    if (!filtered) return [];
    const q = query.trim().toLowerCase();
    return store.nodes.filter((n) => {
      if (!optional && n.track !== 'core') return false;
      const lbl = tierLabel(n.tier);
      if (hidePro && lbl === 'Pro') return false;
      if (levelFilter && lbl !== levelFilter) return false;
      if (!q) return true;
      return (
        n.name.toLowerCase().includes(q) ||
        n.id.toLowerCase().includes(q) ||
        (n.signals ?? []).some((s) => s.toLowerCase().includes(q))
      );
    });
  }, [filtered, query, levelFilter, hidePro, optional, store.nodes]);

  const toggleStage = (num: number) => {
    setOpenStages((prev) => {
      const next = new Set(prev);
      if (next.has(num)) next.delete(num);
      else next.add(num);
      return next;
    });
  };

  const renderStage = (stage: (typeof ROADMAP_STAGES)[number]) => {
    const resolved = stage.patterns
      .map((id) => store.nodeById.get(id))
      .filter((n): n is TaxonomyNode => Boolean(n))
      .filter((n) => !hidePro || tierLabel(n.tier) !== 'Pro')
      .filter((n) => !levelFilter || tierLabel(n.tier) === levelFilter);
    if (resolved.length === 0) return null;
    const subs = resolved.flatMap((p) => subsByParent.get(p.id) ?? []);
    const done = subs.filter((s) => store.statusForNode(s.id) !== 'Not started').length;
    const ratio = subs.length === 0 ? 0 : (done / subs.length) * 100;
    const isOpen = openStages.has(stage.number);

    return (
      <div key={stage.number} className="neo-box sm">
        <button className="accordion-head" onClick={() => toggleStage(stage.number)}>
          <div className="stage-num">{String(stage.number).padStart(2, '0')}</div>
          <div className="grow">
            <div style={{ fontWeight: 700, fontSize: '1.12rem' }}>{stage.name}</div>
            <div className="muted small">
              {resolved.length} modules · {done} / {subs.length} started
            </div>
            <div className="progress-track" style={{ marginTop: 6, height: 6 }}>
              <div className="progress-fill" style={{ width: `${ratio}%` }} />
            </div>
          </div>
          {isOpen ? <ChevronDown size={20} /> : <ChevronRight size={20} />}
        </button>
        {isOpen && (
          <div className="accordion-body">
            {resolved.map((pat) => {
              const pSubs = subsByParent.get(pat.id) ?? [];
              const pDone = pSubs.filter((s) => store.statusForNode(s.id) !== 'Not started').length;
              return (
                <button
                  key={pat.id}
                  className="sub-row"
                  onClick={() => navigate({ name: 'node', id: pat.id })}
                >
                  <div className="grow">
                    <div style={{ fontWeight: 600 }}>{pat.name}</div>
                    <div className="muted small">
                      {tierLabel(pat.tier)} · {pDone} / {pSubs.length}
                    </div>
                  </div>
                  <ChevronRight size={18} />
                </button>
              );
            })}
          </div>
        )}
      </div>
    );
  };

  return (
    <div>
      <NeoBox>
        <div className="row">
          <div style={{ fontSize: '1.75rem', fontWeight: 700, color: 'var(--brand)' }}>
            {totalDone} / {coreSubs.length}
          </div>
          <div className="muted grow">started</div>
          <span className="neo-badge tone-teal">{Math.round(totalRatio * 100)}%</span>
        </div>
        <div className="progress-track" style={{ marginTop: 10 }}>
          <div className="progress-fill" style={{ width: `${totalRatio * 100}%` }} />
        </div>
        <div className="stat-grid">
          {(['Basic', 'Core', 'Pro'] as const).map((lbl) => (
            <div key={lbl} className="stat-cell">
              <div className="muted small">{lbl}</div>
              <div style={{ fontWeight: 700, fontSize: '1.1rem' }}>
                {byLevel[lbl].done} / {byLevel[lbl].total}
              </div>
            </div>
          ))}
        </div>
      </NeoBox>

      <div style={{ position: 'relative', marginBottom: 12 }}>
        <Search
          size={18}
          className="muted"
          style={{ position: 'absolute', left: 12, top: 13 }}
        />
        <input
          className="field"
          style={{ paddingLeft: 38 }}
          placeholder="Search patterns or clues"
          value={query}
          onChange={(e) => setQuery(e.target.value)}
        />
      </div>

      <div className="chip-row" style={{ marginBottom: 16 }}>
        <button
          className={`chip ${levelFilter === null ? 'selected' : ''}`}
          onClick={() => setLevelFilter(null)}
        >
          All
        </button>
        {(['Basic', 'Core'] as const).map((lvl) => (
          <button
            key={lvl}
            className={`chip ${levelFilter === lvl ? 'selected' : ''}`}
            onClick={() => setLevelFilter(lvl)}
          >
            {lvl}
          </button>
        ))}
        {!hidePro && (
          <button
            className={`chip ${levelFilter === 'Pro' ? 'selected' : ''}`}
            onClick={() => setLevelFilter('Pro')}
          >
            Pro
          </button>
        )}
        <button
          className={`chip ${hidePro ? 'selected' : ''}`}
          onClick={() => {
            const next = !hidePro;
            setHidePro(next);
            if (next && levelFilter === 'Pro') setLevelFilter(null);
          }}
        >
          Hide Pro
        </button>
        <button
          className={`chip ${optional ? 'selected' : ''}`}
          onClick={() => setOptional((v) => !v)}
        >
          Optional
        </button>
      </div>

      {filtered ? (
        searchNodes.length === 0 ? (
          <NeoBox sm tone="neutral">
            No matches
          </NeoBox>
        ) : (
          searchNodes.map((n) => (
            <NeoBox
              key={n.id}
              sm
              tight
              onClick={() =>
                navigate(
                  n.kind === 'subpattern'
                    ? { name: 'studio', id: n.id }
                    : { name: 'node', id: n.id },
                )
              }
            >
              <div className="row">
                <div className="icon-chip tone-teal">
                  {n.kind === 'subpattern' ? <Target size={19} /> : <Waypoints size={19} />}
                </div>
                <div className="grow">
                  <div style={{ fontWeight: 700 }}>{n.name}</div>
                  <div className="muted small">
                    {tierLabel(n.tier)} · {store.statusForNode(n.id)}
                  </div>
                </div>
                <ChevronRight size={19} />
              </div>
            </NeoBox>
          ))
        )
      ) : (
        <>
          {ROADMAP_STAGES.filter((s) => s.number <= 9).map(renderStage)}
          {!hidePro && (
            <>
              <button
                className="btn btn-ghost"
                style={{ marginBottom: 10 }}
                onClick={() => setShowAdvanced((v) => !v)}
              >
                {showAdvanced ? <ChevronDown size={18} /> : <ChevronRight size={18} />}
                Advanced (Stages 10–13)
              </button>
              {showAdvanced &&
                ROADMAP_STAGES.filter((s) => s.number >= 10 && s.number <= 13).map(renderStage)}
            </>
          )}
          {optional && ROADMAP_STAGES.filter((s) => s.number === 14).map(renderStage)}
        </>
      )}
    </div>
  );
}

export function NodePage({
  store,
  id,
  navigate,
}: {
  store: PracticeStore;
  id: string;
  navigate: (route: AppRoute) => void;
}) {
  const node = store.nodeById.get(id);
  if (!node) return <NeoBox badge="Not found" tone="alert">Pattern not found.</NeoBox>;

  const children = store.nodes.filter((n) => n.parent_id === id);
  const covered = children.filter((c) => store.statusForNode(c.id) !== 'Not started').length;
  const pairs = ((store.snapshot.seed.recognition?.confusable_pairs ?? []) as any[]).filter(
    (p) => (p.nodes ?? []).some((nid: string) => nid === id || nid.startsWith(`${id}.`)),
  );

  return (
    <div>
      <NeoBox badge={node.kind === 'pattern' ? 'Pattern' : 'Topic'} tone="teal">
        {node.summary && <p style={{ marginTop: 0 }}>{node.summary}</p>}
        <strong>{covered} / {children.length} sub-patterns started</strong>
      </NeoBox>

      {node.explain_md && (
        <NeoBox badge="How it works" tone="neutral" sm>
          <p style={{ marginTop: 0 }}>{node.explain_md}</p>
          {node.when_not_to_use && (
            <p className="muted" style={{ marginBottom: 0 }}>
              <strong>When not to use:</strong> {node.when_not_to_use}
            </p>
          )}
        </NeoBox>
      )}

      {node.kind === 'pattern' && (node.signals?.length ?? 0) > 0 && (
        <NeoBox badge="Signals" tone="neutral" sm>
          {(node.signals ?? []).join(' · ')}
        </NeoBox>
      )}

      {node.kind === 'pattern' && (
        <NeoBox badge="Recognition routine" tone="blue" sm>
          Write the brute force. Check the data shape and constraints. Look for a forced move or overlapping state. Test your idea on a small example.
        </NeoBox>
      )}

      {pairs.map((pair, idx) => (
        <NeoBox key={idx} badge={pair.pair} tone="alert" sm>
          {pair.discriminator}
        </NeoBox>
      ))}

      {children.map((child) => (
        <NeoBox
          key={child.id}
          sm
          tight
          onClick={() =>
            navigate(
              child.kind === 'subpattern'
                ? { name: 'studio', id: child.id }
                : { name: 'node', id: child.id },
            )
          }
        >
          <div className="row">
            <div className="icon-chip tone-teal">
              <Target size={19} />
            </div>
            <div className="grow">
              <div style={{ fontWeight: 700 }}>{child.name}</div>
              <div className="muted small">
                {tierLabel(child.tier)} · {store.statusForNode(child.id)}
              </div>
            </div>
            <ChevronRight size={19} />
          </div>
        </NeoBox>
      ))}
    </div>
  );
}

const SLOT_LEVELS = [
  'Template', 'Template', 'Variation', 'Variation', 'Variation',
  'Disguised', 'Disguised', 'Trap', 'Combination', 'Timed 35 min',
];

export function StudioPage({
  store,
  id,
  navigate,
  toast,
}: {
  store: PracticeStore;
  id: string;
  navigate: (route: AppRoute) => void;
  toast: (msg: string) => void;
}) {
  const [busy, setBusy] = useState(false);
  const node = store.nodeById.get(id);
  const parent = node?.parent_id ? store.nodeById.get(node.parent_id) : undefined;
  if (!node) return <NeoBox badge="Not found" tone="alert">Sub-pattern not found.</NeoBox>;

  const batches = Object.values(store.snapshot.buckets.practice_batches ?? {})
    .filter((b) => b.subpattern_id === id)
    .sort((a, b) => String(b.created_at ?? '').localeCompare(String(a.created_at ?? '')));
  const activeBatch = batches[0]?.id;
  const slotProblems: Record<number, any> = {};
  if (activeBatch) {
    for (const p of Object.values(store.problems)) {
      if (p.batch_id === activeBatch && p.slot_index) slotProblems[p.slot_index] = p;
    }
  }

  const handleGenerate = async () => {
    setBusy(true);
    try {
      await store.generateBatch(id);
      toast('Generated 10 practice problems');
    } catch (err) {
      toast(err instanceof Error ? err.message : 'Generation failed');
    } finally {
      setBusy(false);
    }
  };

  const handleCopyPrompt = async () => {
    const promptText = `Create 10 original DSA practice problems for ${node.name} (${parent?.name ?? ''}). Slots 1-2 template, 3-5 variation, 6-7 disguised, 8 trap, 9 combination, 10 timed 35m.`;
    await navigator.clipboard.writeText(promptText);
    toast('Prompt copied');
  };

  return (
    <div>
      {node.summary && (
        <NeoBox badge={node.name} tone="teal">
          {node.summary}
        </NeoBox>
      )}

      <div className="row-wrap" style={{ marginBottom: 16 }}>
        <button className="btn btn-primary" disabled={busy} onClick={handleGenerate}>
          <Sparkles size={17} />
          {busy ? 'Generating…' : 'Generate 10'}
        </button>
        <button className="btn btn-outline" onClick={handleCopyPrompt}>
          <Copy size={16} />
          Copy prompt
        </button>
      </div>

      <h3 style={{ margin: '0 0 10px' }}>Practice ladder</h3>
      {SLOT_LEVELS.map((level, idx) => {
        const slot = idx + 1;
        const p = slotProblems[slot];
        const status = !p
          ? 'Empty'
          : store.isProblemSolved(p.id)
          ? 'Solved'
          : store.historyForProblem(p.id).length > 0
          ? 'Attempted'
          : 'Ready';
        return (
          <NeoBox
            key={slot}
            sm
            tight
            onClick={p ? () => navigate({ name: 'problem', id: p.id }) : undefined}
          >
            <div className="row">
              <div className={`stage-num ${p ? 'tone-teal' : 'tone-neutral'}`}>{slot}</div>
              <div className="grow">
                <div style={{ fontWeight: 700 }}>{p?.title ?? 'Empty slot'}</div>
                <div className="muted small">
                  {level} · {status}
                </div>
              </div>
              {p && <ChevronRight size={19} />}
            </div>
          </NeoBox>
        );
      })}
    </div>
  );
}
