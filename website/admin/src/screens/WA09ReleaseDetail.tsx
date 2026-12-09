import { useEffect, useState } from 'react';
import { Link, useNavigate, useParams } from 'react-router-dom';
import { Alert, Badge, Button, Icon, ModalSheet, SkeletonCard, useToast } from '../components/AdminUI';
import { mockReleaseRepo } from '../data/mock';
import type { Release } from '../data/types';

export function WA09ReleaseDetail() {
  const { id = '' } = useParams();
  const navigate = useNavigate();
  const { showToast } = useToast();

  const [loading, setLoading] = useState(true);
  const [release, setRelease] = useState<Release | null>(null);
  const [allReleases, setAllReleases] = useState<Release[]>([]);
  const [withdrawOpen, setWithdrawOpen] = useState(false);
  const [reason, setReason] = useState('');
  const [fallbackVersion, setFallbackVersion] = useState('1.0.6');
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState('');

  async function load() {
    setLoading(true);
    const [rel, list] = await Promise.all([mockReleaseRepo.getById(id), mockReleaseRepo.list()]);
    setRelease(rel);
    setAllReleases(list);
    const candidate = list.find((r) => r.id !== id && r.status !== 'Withdrawn' && r.status !== 'Draft');
    if (candidate) setFallbackVersion(candidate.version);
    setLoading(false);
  }

  useEffect(() => {
    load();
  }, [id]);

  async function handleWithdraw() {
    setError('');
    if (!reason.trim()) {
      setError('Please enter a short reason before withdrawing.');
      return;
    }
    setBusy(true);
    try {
      const updated = await mockReleaseRepo.withdraw(id, reason, fallbackVersion);
      setRelease(updated);
      setWithdrawOpen(false);
      showToast(`Withdrew v${updated.version}`);
    } catch (err) {
      setError((err as Error).message || 'Could not withdraw release.');
    } finally {
      setBusy(false);
    }
  }

  if (loading) return <SkeletonCard />;
  if (!release) return <Alert error icon="error">Release not found.</Alert>;

  const fallbackOptions = allReleases.filter((r) => r.id !== release.id && r.status !== 'Draft' && r.status !== 'Withdrawn');

  return (
    <div className="space-y-6">
      <div className="flex flex-wrap items-start justify-between gap-3">
        <div>
          <div className="flex flex-wrap items-center gap-2">
            <h1 className="text-title-mobile md:text-title text-navy tabular-nums">v{release.version}</h1>
            <Badge highlight={release.status === 'Published'}>{release.status}</Badge>
          </div>
          <p className="text-meta text-secondary tabular-nums">
            Build {release.build} · {release.date} · Minimum supported build {release.minimumSupportedBuild}
          </p>
        </div>

        <div className="flex flex-wrap gap-2">
          {release.status === 'Draft' ? (
            <Button variant="cta" onClick={() => navigate(`/releases/${release.id}/edit`)}>
              Edit draft
            </Button>
          ) : null}
          {release.status === 'Published' ? (
            <Button variant="danger" onClick={() => setWithdrawOpen(true)}>
              Withdraw release
            </Button>
          ) : null}
        </div>
      </div>

      {release.status === 'Withdrawn' && release.withdrawnReason ? (
        <Alert icon="warning" error>
          <strong>Withdrawn:</strong> {release.withdrawnReason} (Fallback version: v{release.fallbackVersion})
        </Alert>
      ) : null}

      <div className="grid grid-cols-1 md:grid-cols-2 gap-4">
        <section className="p-5 rounded-card border border-border-subtle bg-white space-y-2">
          <h2 className="text-subsection text-navy">Installer &amp; public links</h2>
          <p className="text-meta text-secondary tabular-nums">File: {release.fileName || 'None'} ({release.size || '—'})</p>
          {release.sha256 ? (
            <p className="text-[12px] text-secondary break-all tabular-nums">SHA-256: {release.sha256}</p>
          ) : null}
          <div className="flex flex-wrap gap-3 pt-2 text-meta">
            <a href="/download/" target="_blank" rel="noopener noreferrer" className="font-semibold text-cyan-ink hover:text-navy">
              Public Download page ↗
            </a>
            <a
              href={`/releases/detail/?version=${encodeURIComponent(release.version)}`}
              target="_blank"
              rel="noopener noreferrer"
              className="font-semibold text-cyan-ink hover:text-navy"
            >
              Public Release notes ↗
            </a>
          </div>
        </section>

        <section className="p-5 rounded-card border border-border-subtle bg-white space-y-2">
          <h2 className="text-subsection text-navy">Summary</h2>
          <p className="text-meta text-secondary">{release.summary}</p>
          <ul className="list-disc pl-5 text-meta text-secondary space-y-1">
            {release.whatsNew.map((w, i) => (
              <li key={i}>{w}</li>
            ))}
          </ul>
        </section>
      </div>

      <section className="p-5 rounded-card border border-border-subtle bg-white space-y-3">
        <h2 className="text-subsection text-navy">Timeline</h2>
        <ul className="divide-y divide-border-subtle">
          {release.timeline.map((ev, idx) => (
            <li key={idx} className="py-2.5 flex flex-wrap items-center justify-between gap-2 text-meta">
              <span className="text-navy font-medium">{ev.summary}</span>
              <span className="text-secondary tabular-nums">{ev.actor} · {ev.at}</span>
            </li>
          ))}
        </ul>
      </section>

      <div>
        <Link to="/releases" className="inline-flex items-center gap-1 min-h-[44px] text-meta font-semibold text-cyan-ink hover:text-navy">
          <Icon name="arrow_back" />
          <span>Back to Windows Releases</span>
        </Link>
      </div>

      <ModalSheet open={withdrawOpen} title={`Withdraw v${release.version}?`} onClose={() => setWithdrawOpen(false)}>
        <div className="space-y-4">
          <p className="text-meta text-secondary">
            Withdrawing stops the website and Windows updater from offering this version and restores the fallback version.
          </p>

          {error ? (
            <Alert icon="error" error>
              {error}
            </Alert>
          ) : null}

          <div className="space-y-1.5">
            <label htmlFor="withdraw-reason" className="block text-meta font-semibold text-navy">
              Reason for withdrawal
            </label>
            <input
              id="withdraw-reason"
              type="text"
              value={reason}
              onChange={(e) => setReason(e.target.value)}
              placeholder="e.g. Regression in print export dialog"
              className="w-full min-h-[44px] px-3.5 rounded-control border-[1.5px] border-border-control text-body text-navy"
            />
          </div>

          <div className="space-y-1.5">
            <label htmlFor="withdraw-fallback" className="block text-meta font-semibold text-navy">
              Fallback version
            </label>
            <select
              id="withdraw-fallback"
              value={fallbackVersion}
              onChange={(e) => setFallbackVersion(e.target.value)}
              className="w-full min-h-[44px] px-3.5 rounded-control border-[1.5px] border-border-control bg-white text-body text-navy tabular-nums"
            >
              {fallbackOptions.map((fb) => (
                <option key={fb.id} value={fb.version}>
                  v{fb.version} (Build {fb.build})
                </option>
              ))}
            </select>
          </div>

          <div className="flex flex-wrap justify-end gap-2">
            <Button type="button" onClick={() => setWithdrawOpen(false)}>
              Cancel
            </Button>
            <Button type="button" variant="danger" busy={busy} onClick={handleWithdraw}>
              <span>{busy ? 'Withdrawing...' : 'Confirm withdraw'}</span>
            </Button>
          </div>
        </div>
      </ModalSheet>
    </div>
  );
}
