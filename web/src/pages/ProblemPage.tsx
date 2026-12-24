import { ExternalLink, FileEdit } from 'lucide-react';
import { NeoBox } from '../components/NeoBox';
import { parseProblemSections } from '../lib/problemParser';
import { safeUrl } from '../lib/roadmap';
import type { AppRoute } from '../lib/types';
import type { PracticeStore } from '../lib/useStore';

function renderExampleBody(body: string) {
  const lines = body.split('\n');
  return lines.map((line, i) => {
    const match = /^(\s*)(Input|Output|Explanation):(.*)$/i.exec(line);
    return (
      <div key={i}>
        {match ? (
          <>
            {match[1]}
            <strong>{match[2]}:</strong>
            {match[3]}
          </>
        ) : (
          line || '\u00A0'
        )}
      </div>
    );
  });
}

export function ProblemPage({
  store,
  id,
  navigate,
}: {
  store: PracticeStore;
  id: string;
  navigate: (route: AppRoute) => void;
}) {
  const problem = store.problems[id];
  if (!problem) {
    return (
      <NeoBox badge="Not found" tone="alert">
        Problem not found.
      </NeoBox>
    );
  }

  const sections = parseProblemSections(String(problem.statement ?? ''));
  const history = store.historyForProblem(id);
  const url = safeUrl(problem.url);

  return (
    <div>
      {sections.length === 0 ? (
        <NeoBox badge="Question" tone="teal">
          No statement saved
        </NeoBox>
      ) : (
        sections.map((section, idx) => (
          <NeoBox
            key={`${section.title}-${idx}`}
            badge={section.title}
            tone={
              section.kind === 'constraints'
                ? 'blue'
                : section.kind === 'example'
                ? 'neutral'
                : 'teal'
            }
          >
            {section.kind === 'example' ? (
              renderExampleBody(section.body)
            ) : (
              <p className="pre-wrap">{section.body}</p>
            )}
          </NeoBox>
        ))
      )}

      <div className="row-wrap" style={{ marginBottom: 20 }}>
        <button
          className="btn btn-primary"
          onClick={() => navigate({ name: 'log', problemId: id })}
        >
          <FileEdit size={17} />
          Log solution
        </button>
        {url && (
          <a
            className="btn btn-outline"
            href={url}
            target="_blank"
            rel="noreferrer"
            style={{ textDecoration: 'none' }}
          >
            <ExternalLink size={16} />
            Open problem source
          </a>
        )}
      </div>

      <h3 style={{ margin: '0 0 10px' }}>Attempts</h3>
      {history.length === 0 ? (
        <NeoBox sm tone="neutral">
          No attempts yet
        </NeoBox>
      ) : (
        history.map((a) => (
          <NeoBox
            key={a.id}
            sm
            badge={String(a.result ?? 'logged').replace(/_/g, ' ')}
            tone="neutral"
          >
            <div className="muted small" style={{ marginBottom: 8 }}>
              {String(a.created_at ?? '').split('T')[0]} · {a.language ?? 'Language unspecified'}
            </div>
            {a.code && (
              <pre className="mono pre-wrap" style={{ marginBottom: 8 }}>
                {a.code}
              </pre>
            )}
            {a.notes && <p className="pre-wrap">{a.notes}</p>}
          </NeoBox>
        ))
      )}
    </div>
  );
}
