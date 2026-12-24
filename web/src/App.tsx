import { useCallback, useEffect, useRef, useState } from 'react';
import {
  ArrowLeft,
  BarChart3,
  CalendarDays,
  CheckSquare,
  History,
  LayoutGrid,
  LogOut,
  NotebookPen,
  Settings,
} from 'lucide-react';
import { NeoBox } from './components/NeoBox';
import { signOut } from './api/storage';
import { SignInPage } from './pages/SignInPage';
import { usePracticeStore } from './lib/useStore';
import type { AppRoute } from './lib/types';
import { AnalyticsPage, ReportDetailPage, ReportsListPage } from './pages/AnalyticsPage';
import { LibraryPage, NodePage, StudioPage } from './pages/LibraryPages';
import { LogPage } from './pages/LogPage';
import { DuePage, HistoryPage, RevisionPage, SettingsPage } from './pages/OtherPages';
import { ProblemPage } from './pages/ProblemPage';
import { SheetDetailPage, SheetsPage, ZenSheetPage } from './pages/SheetsPage';
import { TodayPage } from './pages/TodayPage';

const NAV_TABS: Array<{ key: AppRoute['name']; label: string; Icon: typeof CalendarDays }> = [
  { key: 'today', label: 'Today', Icon: CalendarDays },
  { key: 'library', label: 'Library', Icon: LayoutGrid },
  { key: 'sheets', label: 'Sheets', Icon: CheckSquare },
  { key: 'log', label: 'Log', Icon: NotebookPen },
  { key: 'settings', label: 'Settings', Icon: Settings },
];

const ROOT_TABS = new Set<AppRoute['name']>(['today', 'library', 'sheets', 'log', 'settings']);

function activeRootTab(route: AppRoute): AppRoute['name'] {
  if (ROOT_TABS.has(route.name)) return route.name;
  if (route.name === 'node' || route.name === 'studio') return 'library';
  if (route.name === 'sheet' || route.name === 'zen') return 'sheets';
  return 'today';
}

export default function App() {
  const [token, setToken] = useState(() => sessionStorage.getItem('pattern-studio-session'));
  const onSignIn = useCallback((nextToken: string) => {
    sessionStorage.setItem('pattern-studio-session', nextToken);
    setToken(nextToken);
  }, []);

  if (!token) return <SignInPage onSignIn={onSignIn} />;

  function logout() {
    sessionStorage.removeItem('pattern-studio-session');
    setToken(null);
    void signOut(token!).catch(() => {});
  }

  return <Workspace key={token} token={token} onSignOut={logout} />;
}

function Workspace({ token, onSignOut }: { token: string; onSignOut: () => void }) {
  const { store, loading, error, refresh } = usePracticeStore(token);
  const [stack, setStack] = useState<AppRoute[]>([{ name: 'today' }]);
  const [toastMsg, setToastMsg] = useState<string | null>(null);
  const toastTimer = useRef<number | null>(null);

  const route = stack[stack.length - 1];
  const isRoot = stack.length === 1;

  const toast = useCallback((msg: string) => {
    setToastMsg(msg);
    if (toastTimer.current) window.clearTimeout(toastTimer.current);
    toastTimer.current = window.setTimeout(() => setToastMsg(null), 2600);
  }, []);

  useEffect(() => {
    return () => {
      if (toastTimer.current) window.clearTimeout(toastTimer.current);
    };
  }, []);

  const navigate = useCallback((next: AppRoute) => {
    if (ROOT_TABS.has(next.name)) {
      setStack([next]);
    } else {
      setStack((prev) => [...prev, next]);
    }
    window.scrollTo({ top: 0, behavior: 'instant' as ScrollBehavior });
  }, []);

  const back = useCallback(() => {
    setStack((prev) => (prev.length > 1 ? prev.slice(0, -1) : prev));
  }, []);

  const title = (() => {
    if (!store) return 'Pattern Studio';
    switch (route.name) {
      case 'today':
        return 'Daily Card';
      case 'library':
        return 'Pattern Library';
      case 'node':
        return store.nodeById.get(route.id)?.name ?? 'Pattern';
      case 'studio':
        return store.nodeById.get(route.id)?.name ?? 'Studio';
      case 'problem':
        return store.problems[route.id]?.title ?? 'Problem';
      case 'sheets':
        return 'Sheets';
      case 'sheet':
        return store.sheets.find((s) => s.id === route.id)?.name ?? 'Sheet';
      case 'zen':
        return 'Zen mode';
      case 'log':
        return 'Paste a solution';
      case 'settings':
        return 'Settings';
      case 'analytics':
        return 'Analytics';
      case 'reports':
        return 'Weekly reports';
      case 'report':
        return 'Weekly report';
      case 'history':
        return 'Practice history';
      case 'due':
        return 'Due today';
      case 'revision':
        return 'Weekly revision';
    }
  })();

  if (loading && !store) {
    return (
      <div className="page-container" style={{ paddingTop: 96, maxWidth: 460 }}>
        <NeoBox badge="Pattern Studio" tone="teal">
          Loading practice data…
        </NeoBox>
      </div>
    );
  }

  if (error && !store) {
    return (
      <div className="page-container" style={{ paddingTop: 96, maxWidth: 480 }}>
        <NeoBox badge="Connection required" tone="alert">
          <p style={{ marginTop: 0 }}>
            Connect to your backend to load your practice data. An internet connection is required.
          </p>
          <p className="muted small">{error}</p>
          <button className="btn btn-primary" onClick={() => void refresh()}>
            Retry
          </button>
          <button className="btn btn-outline" onClick={onSignOut}>Sign out</button>
        </NeoBox>
      </div>
    );
  }

  if (!store) return null;

  const activeTab = activeRootTab(route);

  return (
    <div className="app-shell">
      <aside className="sidebar" aria-label="Primary navigation">
        <div className="brand-lockup">
          <div className="brand-mark">PS</div>
          <div className="brand-name">Pattern Studio</div>
        </div>
        {NAV_TABS.map(({ key, label, Icon }) => (
          <button
            key={key}
            className={`nav-item ${activeTab === key ? 'active' : ''}`}
            onClick={() => navigate({ name: key } as AppRoute)}
          >
            <Icon size={19} />
            <span>{label}</span>
          </button>
        ))}
      </aside>

      <div className="main-area">
        <header className="topbar">
          {!isRoot && (
            <button className="icon-btn" aria-label="Back" onClick={back}>
              <ArrowLeft size={19} />
            </button>
          )}
          <h1 className="topbar-title">{title}</h1>
          <button className="icon-btn" aria-label="Sign out" title="Sign out" onClick={onSignOut}>
            <LogOut size={19} />
          </button>
          <button
            className="icon-btn"
            aria-label="Analytics"
            title="Analytics"
            onClick={() => navigate({ name: 'analytics' })}
          >
            <BarChart3 size={19} />
          </button>
          <button
            className="icon-btn"
            aria-label="Practice history"
            title="Practice history"
            onClick={() => navigate({ name: 'history' })}
          >
            <History size={19} />
          </button>
        </header>

        <main className="page-container">
          {route.name === 'today' && <TodayPage store={store} navigate={navigate} />}
          {route.name === 'library' && <LibraryPage store={store} navigate={navigate} />}
          {route.name === 'node' && (
            <NodePage store={store} id={route.id} navigate={navigate} />
          )}
          {route.name === 'studio' && (
            <StudioPage store={store} id={route.id} navigate={navigate} toast={toast} />
          )}
          {route.name === 'problem' && (
            <ProblemPage store={store} id={route.id} navigate={navigate} />
          )}
          {route.name === 'sheets' && <SheetsPage store={store} navigate={navigate} />}
          {route.name === 'sheet' && (
            <SheetDetailPage store={store} id={route.id} navigate={navigate} />
          )}
          {route.name === 'zen' && (
            <ZenSheetPage store={store} sheetId={route.sheetId} navigate={navigate} />
          )}
          {route.name === 'log' && (
            <LogPage
              store={store}
              problemId={route.problemId}
              navigate={navigate}
              toast={toast}
            />
          )}
          {route.name === 'settings' && <SettingsPage store={store} toast={toast} />}
          {route.name === 'analytics' && <AnalyticsPage store={store} navigate={navigate} />}
          {route.name === 'reports' && <ReportsListPage store={store} navigate={navigate} />}
          {route.name === 'report' && <ReportDetailPage store={store} id={route.id} />}
          {route.name === 'history' && <HistoryPage store={store} navigate={navigate} />}
          {route.name === 'due' && <DuePage store={store} navigate={navigate} />}
          {route.name === 'revision' && <RevisionPage store={store} />}
        </main>
      </div>

      <nav className="bottom-nav" aria-label="Bottom navigation">
        {NAV_TABS.map(({ key, label, Icon }) => (
          <button
            key={key}
            className={`nav-item ${activeTab === key ? 'active' : ''}`}
            onClick={() => navigate({ name: key } as AppRoute)}
          >
            <Icon size={20} />
            <span>{label}</span>
          </button>
        ))}
      </nav>

      {toastMsg && (
        <div className="toast" role="status" aria-live="polite">
          {toastMsg}
        </div>
      )}
    </div>
  );
}
