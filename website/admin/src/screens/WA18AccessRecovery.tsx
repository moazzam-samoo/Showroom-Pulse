import { useNavigate } from 'react-router-dom';
import { Button, Icon } from '../components/AdminUI';

export type RecoveryKind = 'sign-in-required' | 'session-expired' | 'no-permission' | 'not-found' | 'service-error';

const COPY: Record<RecoveryKind, { icon: string; title: string; body: string; cta: string; target: string }> = {
  'sign-in-required': {
    icon: 'lock',
    title: 'Sign-in required',
    body: 'Sign in with your Showroom Pulse Owner account to view Website Admin.',
    cta: 'Go to Sign in',
    target: '/sign-in'
  },
  'session-expired': {
    icon: 'schedule',
    title: 'Session expired',
    body: 'Your Website Admin preview session timed out. Sign in again to continue.',
    cta: 'Sign in again',
    target: '/sign-in'
  },
  'no-permission': {
    icon: 'verified_user',
    title: 'No permission',
    body: 'Only Owner accounts can change Website Admin releases, content, or settings.',
    cta: 'Return to Sign in',
    target: '/sign-in'
  },
  'not-found': {
    icon: 'error',
    title: 'Page not found',
    body: 'This Admin screen or release record could not be found.',
    cta: 'Back to Dashboard',
    target: '/'
  },
  'service-error': {
    icon: 'cloud_off',
    title: 'Information temporarily unavailable',
    body: 'A simulated service error occurred while loading this screen.',
    cta: 'Back to Dashboard',
    target: '/'
  }
};

export function WA18AccessRecovery({ kind }: { kind: RecoveryKind }) {
  const navigate = useNavigate();
  const cfg = COPY[kind];

  return (
    <div className="min-h-[60vh] flex items-center justify-center p-4">
      <div className="w-full max-w-md p-6 rounded-dialog border border-border-subtle bg-white space-y-4 sp-fade-in">
        <Icon name={cfg.icon} size={24} />
        <h1 className="text-section text-navy">{cfg.title}</h1>
        <p className="text-body text-secondary">{cfg.body}</p>
        <div className="flex flex-wrap gap-2">
          <Button variant="cta" onClick={() => navigate(cfg.target)}>
            {cfg.cta}
          </Button>
          <a
            href="/"
            className="inline-flex items-center min-h-[44px] px-3 text-meta font-semibold text-cyan-ink hover:text-navy"
          >
            View public website
          </a>
        </div>
      </div>
    </div>
  );
}
