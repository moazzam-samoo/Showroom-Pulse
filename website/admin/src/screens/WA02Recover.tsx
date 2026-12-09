import React, { useState } from 'react';
import { Link } from 'react-router-dom';
import { Alert, Button, Icon } from '../components/AdminUI';
import { AuthLayout } from '../components/AuthLayout';
import { mockSessionRepo } from '../data/mock';

export function WA02Recover() {
  const [email, setEmail] = useState('');
  const [busy, setBusy] = useState(false);
  const [sent, setSent] = useState(false);

  async function handleSubmit(e: React.FormEvent) {
    e.preventDefault();
    if (!email.trim()) return;
    setBusy(true);
    await mockSessionRepo.recoverPassword(email);
    setBusy(false);
    setSent(true);
  }

  return (
    <AuthLayout>
      <div className="space-y-1.5">
        <h1 className="text-section text-navy">Reset password</h1>
        <p className="text-meta text-secondary">
          Enter your Owner email address and we will send a password recovery link.
        </p>
      </div>

      {sent ? (
        <Alert icon="check_circle">
          If this account exists, a password recovery email has been sent. Check your inbox and spam folder.
        </Alert>
      ) : (
        <form onSubmit={handleSubmit} className="space-y-4">
          <div className="space-y-1.5">
            <label htmlFor="recover-email" className="block text-meta font-semibold text-navy">
              Email address
            </label>
            <div className="relative flex items-center">
              <span className="absolute left-3 text-secondary pointer-events-none inline-flex">
                <Icon name="mail" />
              </span>
              <input
                id="recover-email"
                type="email"
                value={email}
                onChange={(e) => setEmail(e.target.value)}
                className="w-full min-h-[46px] pl-10 pr-3.5 rounded-control border-[1.5px] border-border-control bg-white text-body text-navy"
                placeholder="owner@showroompulse.pk"
                required
              />
            </div>
          </div>
          <Button type="submit" variant="cta" busy={busy} className="w-full">
            <span>{busy ? 'Sending...' : 'Send recovery link'}</span>
          </Button>
        </form>
      )}

      <div className="pt-3 border-t border-border-subtle flex items-center justify-between text-meta">
        <Link to="/sign-in" className="font-semibold text-cyan-ink hover:text-navy">
          ← Back to Sign in
        </Link>
        <a href="/" className="text-secondary hover:text-navy">
          Public website
        </a>
      </div>
    </AuthLayout>
  );
}
