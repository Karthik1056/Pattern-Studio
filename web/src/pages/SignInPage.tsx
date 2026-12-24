import { useRef, useState, type FormEvent } from 'react';
import { signIn } from '../api/storage';
import { NeoBox } from '../components/NeoBox';

export function SignInPage({ onSignIn }: { onSignIn: (token: string) => void }) {
  const busyRef = useRef(false);
  const [creating, setCreating] = useState(false);
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState('');

  async function submit(event: FormEvent<HTMLFormElement>) {
    event.preventDefault();
    if (busyRef.current) return;
    const form = new FormData(event.currentTarget);
    busyRef.current = true;
    setBusy(true);
    setError('');
    try {
      const result = await signIn(creating ? 'signup' : 'login', {
        email: String(form.get('email') ?? ''),
        password: String(form.get('password') ?? ''),
      });
      onSignIn(result.token);
    } catch (failure) {
      setError(failure instanceof Error ? failure.message : 'Could not sign in.');
    } finally {
      busyRef.current = false;
      setBusy(false);
    }
  }

  return (
    <main className="page-container" style={{ paddingTop: 72, maxWidth: 440 }}>
      <NeoBox badge="Pattern Studio" tone="teal">
        <h1>{creating ? 'Create an account' : 'Sign in'}</h1>
        <form onSubmit={submit} style={{ display: 'grid', gap: 12 }}>
          <label htmlFor="practice-email">Email</label>
          <input id="practice-email" name="email" type="email" autoComplete="email" required disabled={busy} />
          <label htmlFor="practice-password">Password</label>
          <input id="practice-password" name="password" type="password" autoComplete={creating ? 'new-password' : 'current-password'} minLength={12} maxLength={128} required disabled={busy} />
          {error && <p role="alert">{error}</p>}
          <button className="btn btn-primary" disabled={busy}>
            {busy ? 'Please wait…' : creating ? 'Create account' : 'Sign in'}
          </button>
          <button className="btn btn-outline" type="button" disabled={busy} onClick={() => { setCreating(!creating); setError(''); }}>
            {creating ? 'Sign in instead' : 'Create an account'}
          </button>
        </form>
      </NeoBox>
    </main>
  );
}
