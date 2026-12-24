import { useEffect, useRef, useState, type FormEvent } from 'react';
import { googleSignInConfig, signIn } from '../api/storage';
import { NeoBox } from '../components/NeoBox';

type GoogleIdentity = {
  initialize(options: { client_id: string; callback: (result: { credential: string }) => void }): void;
  renderButton(element: HTMLElement, options: { theme: string; text: string }): void;
};

function googleIdentity() {
  return (window as Window & { google?: { accounts: { id: GoogleIdentity } } }).google?.accounts.id;
}

let googleScript: Promise<GoogleIdentity> | undefined;
function loadGoogle() {
  return googleScript ??= new Promise<GoogleIdentity>((resolve, reject) => {
    const existing = googleIdentity();
    if (existing) return resolve(existing);
    const script = document.createElement('script');
    script.src = 'https://accounts.google.com/gsi/client';
    script.async = true;
    script.onload = () => {
      const identity = googleIdentity();
      if (identity) resolve(identity);
      else reject(new Error('Google sign-in could not load.'));
    };
    script.onerror = () => reject(new Error('Google sign-in could not load.'));
    document.head.append(script);
  }).catch((error: unknown) => {
    googleScript = undefined;
    throw error;
  });
}

export function SignInPage({ onSignIn }: { onSignIn: (token: string) => void }) {
  const googleButton = useRef<HTMLDivElement>(null);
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

  useEffect(() => {
    let active = true;
    const element = googleButton.current;
    void (async () => {
      const { googleClientId } = await googleSignInConfig();
      if (!googleClientId || !element || !active) return;
      const google = await loadGoogle();
      if (!active) return;
      google.initialize({
        client_id: googleClientId,
        callback: async ({ credential }) => {
          if (!active || busyRef.current) return;
          busyRef.current = true;
          setBusy(true);
          setError('');
          try {
            const result = await signIn('google', { idToken: credential });
            if (active) onSignIn(result.token);
          } catch (failure) {
            if (active) setError(failure instanceof Error ? failure.message : 'Could not sign in with Google.');
          } finally {
            busyRef.current = false;
            if (active) setBusy(false);
          }
        },
      });
      google.renderButton(element, { theme: 'outline', text: 'continue_with' });
    })().catch(() => {});
    return () => {
      active = false;
      element?.replaceChildren();
    };
  }, [onSignIn]);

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
          <div ref={googleButton} />
          <button className="btn btn-outline" type="button" disabled={busy} onClick={() => { setCreating(!creating); setError(''); }}>
            {creating ? 'Sign in instead' : 'Create an account'}
          </button>
        </form>
      </NeoBox>
    </main>
  );
}
