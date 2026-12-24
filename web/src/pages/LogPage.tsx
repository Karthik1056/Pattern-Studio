import { useState } from 'react';
import { NeoBox } from '../components/NeoBox';
import { parsePasteAttempt } from '../lib/roadmap';
import type { AppRoute } from '../lib/types';
import type { PracticeStore } from '../lib/useStore';

export function LogPage({
  store,
  problemId,
  navigate,
  toast,
}: {
  store: PracticeStore;
  problemId?: string;
  navigate: (route: AppRoute) => void;
  toast: (msg: string) => void;
}) {
  const existing = problemId ? store.problems[problemId] : undefined;
  const initialTemplate = existing
    ? `PROBLEM_ID: ${existing.id}\nTITLE: ${existing.title}\nRESULT: solved\nCONFIDENCE: 4\nLANGUAGE: ${store.preferences.language || 'python'}\nCODE:\n\nNOTES:\n`
    : `TITLE: \nRESULT: solved\nCONFIDENCE: 4\nLANGUAGE: ${store.preferences.language || 'python'}\nCODE:\n\nNOTES:\n`;

  const [raw, setRaw] = useState(initialTemplate);
  const [subpatternId, setSubpatternId] = useState<string>(
    existing?.target_subpattern_id ?? '',
  );
  const [busy, setBusy] = useState(false);

  const handleSave = async () => {
    const fields = parsePasteAttempt(raw);
    const title = fields.TITLE || existing?.title || '';
    if (!title) {
      toast('Enter a TITLE before saving.');
      return;
    }
    const conf = Number(fields.CONFIDENCE);
    setBusy(true);
    try {
      await store.saveAttempt({
        problemId: existing?.id,
        title,
        statement: fields.DESCRIPTION || existing?.statement || '',
        subpatternId: subpatternId || existing?.target_subpattern_id || undefined,
        result: (fields.RESULT || 'solved').toLowerCase().replace(/\s+/g, '_'),
        language: fields.LANGUAGE || undefined,
        confidence: Number.isFinite(conf) && conf >= 1 && conf <= 5 ? conf : undefined,
        code: fields.CODE ?? '',
        notes: fields.NOTES ?? '',
        rawPaste: raw,
      });
      toast('Attempt saved');
      navigate(existing ? { name: 'problem', id: existing.id } : { name: 'history' });
    } catch (err) {
      toast(err instanceof Error ? err.message : 'Save failed');
    } finally {
      setBusy(false);
    }
  };

  return (
    <NeoBox badge="Paste attempt" tone="teal">
      <div style={{ marginBottom: 12 }}>
        <label className="muted small" htmlFor="subpat-select">
          Pattern
        </label>
        <select
          id="subpat-select"
          className="field"
          style={{ marginTop: 4 }}
          value={subpatternId}
          onChange={(e) => setSubpatternId(e.target.value)}
        >
          <option value="">Select sub-pattern (optional)</option>
          {store.subpatterns.map((n) => (
            <option key={n.id} value={n.id}>
              {n.id} · {n.name}
            </option>
          ))}
        </select>
      </div>

      <textarea
        className="field"
        value={raw}
        onChange={(e) => setRaw(e.target.value)}
        aria-label="Paste attempt log"
      />

      <div className="row-wrap" style={{ marginTop: 14 }}>
        <button className="btn btn-primary" disabled={busy} onClick={handleSave}>
          {busy ? 'Saving…' : 'Save attempt'}
        </button>
        <button className="btn btn-outline" onClick={() => setRaw(initialTemplate)}>
          Reset
        </button>
      </div>
    </NeoBox>
  );
}
