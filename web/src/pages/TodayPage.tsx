import { ArrowRight, CalendarCheck, ChevronRight, Lock, Repeat, Sparkles } from 'lucide-react';
import { NeoBox } from '../components/NeoBox';
import { localDay } from '../lib/roadmap';
import type { AppRoute } from '../lib/types';
import type { PracticeStore } from '../lib/useStore';

interface TodayPageProps {
  store: PracticeStore;
  navigate: (route: AppRoute) => void;
}

export function TodayPage({ store, navigate }: TodayPageProps) {
  const today = localDay();
  const daily = store.snapshot.buckets.daily_cards?.[today];
  const patternId: string | undefined = daily?.a_node;
  const patternNode = patternId ? store.nodeById.get(patternId) : undefined;
  const problemId: string | undefined = daily?.b_problem;
  const problem = problemId ? store.problems[problemId] : undefined;
  const surpriseId: string | undefined = daily?.surprise_id;

  const doneA = Boolean(daily?.a_done);
  const doneB = problemId ? store.isProblemSolved(problemId) : false;
  const dueCount = Object.keys(store.problems).filter(
    (pid) => !store.isProblemSolved(pid) && store.historyForProblem(pid).length > 0,
  ).length;

  return (
    <div>
      <NeoBox
        badge="Pattern of the Day"
        tone="teal"
        badgeRight={
          <span className={`neo-badge ${doneA ? 'tone-teal' : 'tone-neutral'}`}>
            {doneA ? 'Done' : 'Pending'}
          </span>
        }
      >
        <h2 style={{ margin: '0 0 12px', fontSize: '1.4rem' }}>
          {patternNode?.name ?? 'Pick a pattern from Library'}
        </h2>
        <button
          className="btn btn-primary"
          onClick={() =>
            patternNode
              ? navigate({ name: 'studio', id: patternNode.id })
              : navigate({ name: 'library' })
          }
        >
          {patternNode ? 'Open pattern' : 'Browse library'}
          <ArrowRight size={17} />
        </button>
      </NeoBox>

      <NeoBox
        badge="DSA Problem of the Day"
        tone="blue"
        badgeRight={
          <span className={`neo-badge ${doneB ? 'tone-teal' : 'tone-neutral'}`}>
            {doneB ? 'Done' : 'Pending'}
          </span>
        }
      >
        <h2 style={{ margin: '0 0 12px', fontSize: '1.4rem' }}>
          {problem?.title ?? 'No active sheet problem'}
        </h2>
        <button
          className="btn btn-primary"
          onClick={() =>
            problem
              ? navigate({ name: 'problem', id: problem.id })
              : navigate({ name: 'sheets' })
          }
        >
          {problem ? 'Open problem' : 'Browse sheets'}
          <ArrowRight size={17} />
        </button>
      </NeoBox>

      <NeoBox
        badge="Surprise"
        tone="neutral"
        badgeRight={
          <span className="neo-badge tone-neutral">
            {surpriseId ? 'Open' : 'Locked'}
          </span>
        }
      >
        <div className="row" style={{ marginBottom: 12 }}>
          <div className="icon-chip tone-neutral">
            {surpriseId ? <Sparkles size={19} /> : <Lock size={19} />}
          </div>
          <span className="muted">Unseen recognition challenge</span>
        </div>
        <button
          className="btn btn-primary"
          onClick={() => navigate({ name: 'sheets' })}
        >
          {surpriseId ? 'Open Surprise' : 'Reveal Surprise'}
          <ArrowRight size={17} />
        </button>
      </NeoBox>

      <NeoBox sm tight onClick={() => navigate({ name: 'due' })}>
        <div className="row">
          <div className="icon-chip tone-neutral">
            <CalendarCheck size={19} />
          </div>
          <div className="grow">
            <strong>Due today</strong>
            {dueCount > 0 && <div className="muted small">{dueCount}</div>}
          </div>
          <ChevronRight size={20} />
        </div>
      </NeoBox>

      <NeoBox sm tight onClick={() => navigate({ name: 'revision' })}>
        <div className="row">
          <div className="icon-chip tone-blue">
            <Repeat size={19} />
          </div>
          <div className="grow">
            <strong>Weekly revision</strong>
          </div>
          <ChevronRight size={20} />
        </div>
      </NeoBox>
    </div>
  );
}
