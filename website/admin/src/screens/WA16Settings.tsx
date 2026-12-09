import { useState } from 'react';
import { Alert, Badge, Button, ModalSheet, useToast } from '../components/AdminUI';
import { IS_PREVIEW, resetSampleData } from '../data';
import type { AdminSession } from '../data/types';

export function WA16Settings({
  session,
  onSignOut
}: {
  session: AdminSession;
  onSignOut: () => void;
}) {
  const { showToast } = useToast();
  const [confirmOpen, setConfirmOpen] = useState(false);

  return (
    <div className="space-y-6 max-w-2xl">
      <div>
        <h1 className="text-title-mobile md:text-title text-navy">Account &amp; access</h1>
        <p className="text-meta text-secondary">Signed-in session details and preview workspace controls.</p>
      </div>

      <section className="p-5 rounded-card border border-border-subtle bg-white space-y-3">
        <div className="flex items-center justify-between">
          <h2 className="text-subsection text-navy">Signed-in account</h2>
          <Badge highlight>{session.role}</Badge>
        </div>
        <dl className="space-y-2 text-meta">
          <div>
            <dt className="font-semibold text-navy">Email</dt>
            <dd className="text-secondary">{session.email}</dd>
          </div>
          <div>
            <dt className="font-semibold text-navy">Session started</dt>
            <dd className="text-secondary tabular-nums">{session.signedInAt}</dd>
          </div>
        </dl>

        <div className="pt-2 flex flex-wrap gap-2">
          <Button type="button" variant="danger" onClick={() => setConfirmOpen(true)}>
            Sign out
          </Button>
          {IS_PREVIEW ? (
            <Button
              type="button"
              onClick={() => {
                resetSampleData();
                showToast('Sample preview data reset (sign in again if needed)');
                onSignOut();
              }}
            >
              Reset sample data
            </Button>
          ) : null}
        </div>
      </section>

      <Alert icon="verified_user">
        <strong>Team roles later:</strong> Single-owner access is enabled for this release. Multi-staff permissions arrive in a later phase.
      </Alert>

      <ModalSheet open={confirmOpen} title="Sign out of Website Admin?" onClose={() => setConfirmOpen(false)}>
        <p className="text-meta text-secondary">You will need to sign in again with your Owner password to return to Admin.</p>
        <div className="flex justify-end gap-2 pt-2">
          <Button type="button" onClick={() => setConfirmOpen(false)}>
            Cancel
          </Button>
          <Button
            type="button"
            variant="cta"
            onClick={() => {
              setConfirmOpen(false);
              onSignOut();
            }}
          >
            Confirm sign out
          </Button>
        </div>
      </ModalSheet>
    </div>
  );
}
