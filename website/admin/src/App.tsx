import { useEffect, useState } from 'react';
import { BrowserRouter, Navigate, Route, Routes } from 'react-router-dom';
import { AdminShell } from './app/AdminShell';
import { ToastProvider } from './components/AdminUI';
import { sessionRepo } from './data';
import type { AdminSession } from './data/types';
import { getStateFlag } from './lib/format';
import { WA01SignIn } from './screens/WA01SignIn';
import { WA02Recover } from './screens/WA02Recover';
import { WA03Dashboard } from './screens/WA03Dashboard';
import { WA04Releases } from './screens/WA04Releases';
import { WA05ReleaseDetails } from './screens/WA05ReleaseDetails';
import { WA06ReleaseInstaller } from './screens/WA06ReleaseInstaller';
import { WA07ReleaseNotes } from './screens/WA07ReleaseNotes';
import { WA08ReleaseReview } from './screens/WA08ReleaseReview';
import { WA09ReleaseDetail } from './screens/WA09ReleaseDetail';
import { WA10Android } from './screens/WA10Android';
import { WA11ContentList } from './screens/WA11ContentList';
import { WA12ContentEditor } from './screens/WA12ContentEditor';
import { WA13Media } from './screens/WA13Media';
import { WA14PlansPreview } from './screens/WA14PlansPreview';
import { WA15Activity } from './screens/WA15Activity';
import { WA16Settings } from './screens/WA16Settings';
import { WA17Support } from './screens/WA17Support';
import { WA18AccessRecovery } from './screens/WA18AccessRecovery';

function ProtectedRoutes({
  session,
  onSignOut
}: {
  session: AdminSession | null;
  onSignOut: () => void;
}) {
  const flag = getStateFlag();
  if (flag === 'expired') return <WA18AccessRecovery kind="session-expired" />;
  if (flag === 'no-permission') return <WA18AccessRecovery kind="no-permission" />;
  if (!session) return <Navigate to="/sign-in" replace />;

  return (
    <AdminShell session={session} onSignOut={onSignOut}>
      <Routes>
        <Route path="/" element={<WA03Dashboard />} />
        <Route path="/releases" element={<WA04Releases />} />
        <Route path="/releases/:id/edit" element={<WA05ReleaseDetails />} />
        <Route path="/releases/:id/installer" element={<WA06ReleaseInstaller />} />
        <Route path="/releases/:id/notes" element={<WA07ReleaseNotes />} />
        <Route path="/releases/:id/review" element={<WA08ReleaseReview />} />
        <Route path="/releases/:id" element={<WA09ReleaseDetail />} />
        <Route path="/android" element={<WA10Android />} />
        <Route path="/content" element={<WA11ContentList />} />
        <Route path="/content/:page" element={<WA12ContentEditor />} />
        <Route path="/media" element={<WA13Media />} />
        <Route path="/plans" element={<WA14PlansPreview />} />
        <Route path="/activity" element={<WA15Activity />} />
        <Route path="/support" element={<WA17Support />} />
        <Route path="/settings" element={<WA16Settings session={session} onSignOut={onSignOut} />} />
        <Route path="*" element={<WA18AccessRecovery kind="not-found" />} />
      </Routes>
    </AdminShell>
  );
}

export function App({ initialSession }: { initialSession?: AdminSession | null }) {
  const [session, setSession] = useState<AdminSession | null>(() =>
    initialSession !== undefined ? initialSession : sessionRepo.getSession()
  );
  // Firebase restores a saved login asynchronously; wait for it before routing.
  const [restoring, setRestoring] = useState(initialSession === undefined);
  const [restoreError, setRestoreError] = useState('');

  useEffect(() => {
    if (initialSession !== undefined) return;
    let alive = true;
    sessionRepo
      .restore()
      .then((s) => {
        if (alive) setSession(s);
      })
      .catch((err: unknown) => {
        if (alive) setRestoreError(err instanceof Error ? err.message : 'Could not start the admin.');
      })
      .finally(() => {
        if (alive) setRestoring(false);
      });
    return () => {
      alive = false;
    };
  }, [initialSession]);

  async function handleSignOut() {
    await sessionRepo.signOut();
    setSession(null);
  }

  if (restoring || restoreError) {
    return (
      <div className="min-h-screen flex items-center justify-center p-6 text-meta text-secondary" role="status" aria-live="polite">
        {restoreError || 'Loading Website Admin…'}
      </div>
    );
  }

  return (
    <ToastProvider>
      <BrowserRouter basename="/admin">
        <Routes>
          <Route path="/sign-in" element={<WA01SignIn onSuccess={setSession} />} />
          <Route path="/recover" element={<WA02Recover />} />
          <Route path="/*" element={<ProtectedRoutes session={session} onSignOut={handleSignOut} />} />
        </Routes>
      </BrowserRouter>
    </ToastProvider>
  );
}
