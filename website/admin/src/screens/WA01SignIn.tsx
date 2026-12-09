import React, { useState } from 'react';
import { Link, useNavigate } from 'react-router-dom';
import { Alert, Button, Icon } from '../components/AdminUI';
import { AuthLayout } from '../components/AuthLayout';
import { mockSessionRepo } from '../data/mock';
import type { AdminSession } from '../data/types';
import { getStateFlag } from '../lib/format';

export function WA01SignIn({ onSuccess }: { onSuccess: (session: AdminSession) => void }) {
  const [email, setEmail] = useState('owner@showroompulse.pk');
  const [password, setPassword] = useState('');
  const [showPass, setShowPass] = useState(false);
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState('');
  const navigate = useNavigate();
  const stateFlag = getStateFlag();

  async function handleSubmit(e: React.FormEvent) {
    e.preventDefault();
    setError('');
    if (stateFlag === 'offline') {
      setError('You appear to be offline. Reconnect to sign in to Website Admin.');
      return;
    }
    if (stateFlag === 'no-access') {
      setError('This account does not have Owner access for Website Admin.');
      return;
    }
    setBusy(true);
    try {
      const session = await mockSessionRepo.signIn(email, password);
      onSuccess(session);
      navigate('/', { replace: true });
    } catch (err) {
      setError((err as Error).message || 'Could not sign in.');
    } finally {
      setBusy(false);
    }
  }

  return (
    <AuthLayout>
      <div className="space-y-1.5">
        <div className="flex items-center gap-2 text-cyan-ink text-[13px] font-semibold">
          <Icon name="verified_user" />
          <span>Owner Sign-in</span>
        </div>
        <h1 className="text-section text-navy">Sign in to Website Admin</h1>
        <p className="text-meta text-secondary">Enter your Owner email and password to manage releases and website content.</p>
      </div>

      <Alert icon="info">
        UI preview mode: enter any email and password <code className="font-semibold">preview</code> to continue as Owner.
      </Alert>

      {error ? (
        <Alert icon="error" error>
          {error}
        </Alert>
      ) : null}

      <form onSubmit={handleSubmit} className="space-y-4" noValidate>
        <div className="space-y-1.5">
          <label htmlFor="signin-email" className="block text-meta font-semibold text-navy">
            Email address
          </label>
          <div className="relative flex items-center">
            <span className="absolute left-3 text-secondary pointer-events-none inline-flex">
              <Icon name="mail" />
            </span>
            <input
              id="signin-email"
              type="email"
              value={email}
              onChange={(e) => setEmail(e.target.value)}
              className="w-full min-h-[46px] pl-10 pr-3.5 rounded-control border-[1.5px] border-border-control bg-white text-body text-navy"
              placeholder="owner@showroompulse.pk"
              required
            />
          </div>
        </div>

        <div className="space-y-1.5">
          <label htmlFor="signin-password" className="block text-meta font-semibold text-navy">
            Password
          </label>
          <div className="relative flex items-center">
            <span className="absolute left-3 text-secondary pointer-events-none inline-flex">
              <Icon name="lock" />
            </span>
            <input
              id="signin-password"
              type={showPass ? 'text' : 'password'}
              value={password}
              onChange={(e) => setPassword(e.target.value)}
              className="w-full min-h-[46px] pl-10 pr-12 rounded-control border-[1.5px] border-border-control bg-white text-body text-navy"
              placeholder="Enter preview"
              required
            />
            <button
              type="button"
              onClick={() => setShowPass((v) => !v)}
              aria-label={showPass ? 'Hide password' : 'Show password'}
              className="absolute right-1 min-w-[40px] min-h-[40px] inline-flex items-center justify-center rounded-control text-secondary hover:text-navy"
            >
              <Icon name={showPass ? 'visibility_off' : 'visibility'} />
            </button>
          </div>
        </div>

        <Button type="submit" variant="cta" busy={busy} className="w-full">
          <span>{busy ? 'Signing in...' : 'Sign in'}</span>
        </Button>
      </form>

      <div className="flex items-center justify-between pt-3 border-t border-border-subtle text-meta">
        <Link to="/recover" className="text-cyan-ink font-semibold hover:text-navy">
          Forgot password?
        </Link>
        <a href="/" className="text-secondary hover:text-navy">
          ← Public website
        </a>
      </div>
    </AuthLayout>
  );
}
