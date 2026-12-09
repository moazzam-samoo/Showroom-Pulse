import { useEffect, useState } from 'react';
import { useNavigate, useParams } from 'react-router-dom';
import { Alert, Badge, Button, ModalSheet, SkeletonCard, Stepper, useToast } from '../components/AdminUI';
import { releaseRepo } from '../data';
import type { Release } from '../data/types';
import { getStateFlag } from '../lib/format';

export function WA08ReleaseReview() {
  const { id = '' } = useParams();
  const navigate = useNavigate();
  const { showToast } = useToast();

  const [loading, setLoading] = useState(true);
  const [release, setRelease] = useState<Release | null>(null);
  const [confirmOpen, setConfirmOpen] = useState(false);
  const [publishing, setPublishing] = useState(false);
  const [error, setError] = useState('');

  useEffect(() => {
    releaseRepo.getById(id).then((rel) => {
      setRelease(rel);
      setLoading(false);
    });
  }, [id]);

  async function handlePublishConfirm() {
    setError('');
    const flag = getStateFlag();
    if (flag === 'conflict') {
      setConfirmOpen(false);
      setError('Someone published meanwhile, reload to see the latest live version before publishing.');
      return;
    }
    if (flag === 'error') {
      setConfirmOpen(false);
      setError('Publish failed due to a simulated network error. Try again.');
      return;
    }

    setPublishing(true);
    try {
      // the published release takes its installer's id, not the draft's
      const published = await releaseRepo.publish(id);
      setConfirmOpen(false);
      showToast(`Published v${release?.version}`);
      navigate(`/releases/${published.id}`);
    } catch (err) {
      setError((err as Error).message || 'Could not publish release.');
    } finally {
      setPublishing(false);
    }
  }

  const wizardSteps = [
    { label: 'Details', to: `/releases/${id}/edit` },
    { label: 'Installer', to: `/releases/${id}/installer` },
    { label: 'Release notes', to: `/releases/${id}/notes` },
    { label: 'Review', to: `/releases/${id}/review` }
  ];

  if (loading) return <SkeletonCard />;
  if (!release) return <Alert error icon="error">Release draft not found.</Alert>;

  return (
    <div className="space-y-6">
      <div>
        <h1 className="text-title-mobile md:text-title text-navy">Review &amp; publish</h1>
        <p className="text-meta text-secondary">Preview how this release will look on the Download page and Windows Settings → Updates.</p>
      </div>

      <Stepper currentStep={4} steps={wizardSteps} onNavigate={(to) => navigate(to)} />

      {error ? (
        <Alert icon="error" error>
          <div className="flex flex-wrap items-center justify-between gap-2">
            <span>{error}</span>
            {error.includes('reload') ? (
              <Button type="button" onClick={() => window.location.reload()}>
                Reload
              </Button>
            ) : null}
          </div>
        </Alert>
      ) : null}

      <div className="grid grid-cols-1 md:grid-cols-2 gap-4">
        <article className="p-5 rounded-card border border-border-subtle bg-white space-y-3">
          <div className="text-[13px] font-semibold text-secondary">Public Download Card Preview</div>
          <div className="flex items-center justify-between">
            <h2 className="text-subsection text-navy tabular-nums">Showroom Pulse v{release.version}</h2>
            <Badge highlight>Latest</Badge>
          </div>
          <div className="text-meta text-secondary tabular-nums">
            {release.fileName || 'No installer'} · {release.size || '—'} · Windows 10/11 x64
          </div>
          <p className="text-meta text-secondary">{release.summary || 'No summary added.'}</p>
        </article>

        <article className="p-5 rounded-card border border-border-subtle bg-card space-y-3">
          <div className="text-[13px] font-semibold text-secondary">Windows In-App Update Card Preview</div>
          <div className="p-4 rounded-card border border-border-subtle bg-white space-y-2">
            <div className="font-semibold text-navy tabular-nums">Update available: v{release.version}</div>
            <p className="text-[13px] text-secondary">{release.summary}</p>
            <div className="text-[12px] text-secondary tabular-nums">Minimum supported build: {release.minimumSupportedBuild}</div>
          </div>
        </article>
      </div>

      <div className="flex flex-wrap items-center justify-between gap-3 pt-2 border-t border-border-subtle">
        <Button type="button" onClick={() => navigate(`/releases/${id}/notes`)}>
          ← Back to Notes
        </Button>
        <Button type="button" variant="cta" onClick={() => setConfirmOpen(true)}>
          Publish release
        </Button>
      </div>

      <ModalSheet open={confirmOpen} title={`Publish Showroom Pulse v${release.version}?`} onClose={() => setConfirmOpen(false)}>
        <p className="text-body text-secondary">
          Publishing will make v{release.version} the active download on the public website and notify Windows showroom PCs on their next update check.
        </p>
        <div className="flex flex-wrap justify-end gap-2 pt-2">
          <Button type="button" onClick={() => setConfirmOpen(false)}>
            Cancel
          </Button>
          <Button type="button" variant="cta" busy={publishing} onClick={handlePublishConfirm}>
            <span>{publishing ? 'Publishing...' : 'Confirm publish'}</span>
          </Button>
        </div>
      </ModalSheet>
    </div>
  );
}
