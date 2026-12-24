import { useState } from 'react';
import { ChevronRight, Cloud, Code2, Eye, RefreshCw } from 'lucide-react';
import { NeoBox } from '../components/NeoBox';
import type { AppRoute } from '../lib/types';
import type { PracticeStore } from '../lib/useStore';

export function HistoryPage({
  store,
  navigate,
}: {
  store: PracticeStore;
  navigate: (route: AppRoute) => void;
}) {
  return (
    <div>
      {store.attempts.length === 0 ? (
        <NeoBox badge="No attempts yet" tone="neutral">
          Log a solution or open a problem from Sheets or Library.
        </NeoBox>
      ) : (
        store.attempts.map((a) => {
          const prob = store.problems[a.problem_id];
          return (
            <NeoBox
              key={a.id}
              sm
              tight
              onClick={() => prob && navigate({ name: 'problem', id: prob.id })}
            >
              <div className="row">
                <div className="grow">
                  <div style={{ fontWeight: 700 }}>{prob?.title ?? 'Practice problem'}</div>
                  <div className="muted small">
                    {String(a.result ?? 'logged').replace(/_/g, ' ')} ·{' '}
                    {String(a.created_at ?? '').split('T')[0]}
                  </div>
                </div>
                <ChevronRight size={19} />
              </div>
            </NeoBox>
          );
        })
      )}
    </div>
  );
}

export function DuePage({
  store,
  navigate,
}: {
  store: PracticeStore;
  navigate: (route: AppRoute) => void;
}) {
  const due = Object.values(store.problems).filter(
    (p) => !store.isProblemSolved(p.id) && store.historyForProblem(p.id).length > 0,
  );
  return (
    <div>
      {due.length === 0 ? (
        <NeoBox badge="All clear" tone="teal">
          You’re caught up on reviews.
        </NeoBox>
      ) : (
        due.map((p) => (
          <NeoBox
            key={p.id}
            sm
            tight
            onClick={() => navigate({ name: 'problem', id: p.id })}
          >
            <div className="row">
              <div className="grow">
                <div style={{ fontWeight: 700 }}>{p.title}</div>
                <div className="muted small">Needs review</div>
              </div>
              <ChevronRight size={19} />
            </div>
          </NeoBox>
        ))
      )}
    </div>
  );
}

export function RevisionPage({
  store,
}: {
  store: PracticeStore;
}) {
  return (
    <div>
      {store.revisions.length === 0 ? (
        <NeoBox badge="Upcoming" tone="blue">
          No weekly revision sessions yet.
        </NeoBox>
      ) : (
        store.revisions.map((r) => (
          <NeoBox
            key={r.id}
            badge={String(r.scheduled_day ?? r.id)}
            tone="blue"
            sm
          >
            {(r.items ?? []).length} targets
          </NeoBox>
        ))
      )}
    </div>
  );
}

export function SettingsPage({
  store,
  toast,
}: {
  store: PracticeStore;
  toast: (msg: string) => void;
}) {
  const [showStorage, setShowStorage] = useState(false);
  const [langDraft, setLangDraft] = useState(String(store.preferences.language ?? ''));
  const hidePatterns = Boolean(store.preferences.hide_pattern_names ?? true);

  return (
    <div>
      <NeoBox sm tight onClick={() => setShowStorage(true)}>
        <div className="row">
          <div className="icon-chip tone-blue">
            <Cloud size={19} />
          </div>
          <div className="grow">
            <strong>Online storage</strong>
            <div className="muted small">Practice data syncs online automatically.</div>
          </div>
          <ChevronRight size={19} />
        </div>
      </NeoBox>

      <NeoBox sm tight onClick={() => void store.setPreference('hide_pattern_names', !hidePatterns)}>
        <div className="row">
          <div className="icon-chip tone-teal">
            <Eye size={19} />
          </div>
          <div className="grow">
            <strong>Hide pattern names in sheets</strong>
            <div className="muted small">{hidePatterns ? 'On' : 'Off'}</div>
          </div>
          <span className={`neo-badge ${hidePatterns ? 'tone-teal' : 'tone-neutral'}`}>
            {hidePatterns ? 'On' : 'Off'}
          </span>
        </div>
      </NeoBox>

      <NeoBox badge="Default solution language" tone="neutral" sm>
        <div className="row-wrap">
          <Code2 size={18} className="muted" />
          <input
            className="field"
            style={{ maxWidth: 260 }}
            placeholder="e.g. python, cpp, java"
            value={langDraft}
            onChange={(e) => setLangDraft(e.target.value)}
          />
          <button
            className="btn btn-primary"
            onClick={async () => {
              try {
                await store.setPreference('language', langDraft.trim());
                toast('Setting saved');
              } catch {
                toast('Could not save setting');
              }
            }}
          >
            Save
          </button>
        </div>
      </NeoBox>

      <NeoBox sm tight onClick={() => void store.refresh().then(() => toast('Synced'))}>
        <div className="row">
          <div className="icon-chip tone-neutral">
            <RefreshCw size={18} />
          </div>
          <div className="grow">
            <strong>Sync now</strong>
            <div className="muted small">
              Revision #{store.snapshot.revision}
            </div>
          </div>
        </div>
      </NeoBox>

      {showStorage && (
        <div className="modal-backdrop" onClick={() => setShowStorage(false)}>
          <div className="modal-card" onClick={(e) => e.stopPropagation()}>
            <h3 style={{ marginTop: 0, color: 'var(--brand)' }}>Online storage</h3>
            <p className="muted">
              Your practice data is stored online. Check your internet connection and retry if it cannot be loaded.
            </p>
            <div style={{ display: 'flex', justifyContent: 'flex-end' }}>
              <button className="btn btn-primary" onClick={() => setShowStorage(false)}>
                Close
              </button>
            </div>
          </div>
        </div>
      )}
    </div>
  );
}
