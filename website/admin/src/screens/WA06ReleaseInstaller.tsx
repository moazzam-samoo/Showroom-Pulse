import { useEffect, useState } from 'react';
import { useNavigate, useParams } from 'react-router-dom';
import { Alert, Badge, Button, Icon, SkeletonCard, Stepper } from '../components/AdminUI';
import { mockReleaseRepo } from '../data/mock';
import type { Release, VerifiedInstaller } from '../data/types';
import { getQueryParam, getStateFlag } from '../lib/format';

export function WA06ReleaseInstaller() {
  const { id = '' } = useParams();
  const navigate = useNavigate();

  const [loading, setLoading] = useState(true);
  const [saving, setSaving] = useState(false);
  const [release, setRelease] = useState<Release | null>(null);
  const [installers, setInstallers] = useState<VerifiedInstaller[]>([]);
  const [selectedId, setSelectedId] = useState('');
  const [error, setError] = useState('');
  const [uploadDemoState, setUploadDemoState] = useState<'idle' | 'uploading' | 'done'>('idle');

  const emptyFlag = getStateFlag() === 'empty';
  const showUploadVariant = getQueryParam('upload') === '1';

  useEffect(() => {
    Promise.all([mockReleaseRepo.getById(id), mockReleaseRepo.listVerifiedInstallers()]).then(([rel, list]) => {
      setRelease(rel);
      const effectiveList = emptyFlag ? [] : list;
      setInstallers(effectiveList);
      if (rel?.installerId) {
        setSelectedId(rel.installerId);
      } else if (effectiveList.length > 0) {
        const match = effectiveList.find((item) => item.versionHint === rel?.version) || effectiveList[0];
        setSelectedId(match.id);
      }
      setLoading(false);
    });
  }, [id, emptyFlag]);

  async function handleNext() {
    setError('');
    const chosen = installers.find((i) => i.id === selectedId);
    if (!chosen) {
      setError('Select a verified Windows installer first.');
      return;
    }

    setSaving(true);
    try {
      await mockReleaseRepo.saveDraft({
        id,
        installerId: chosen.id,
        fileName: chosen.fileName,
        size: chosen.size,
        sha256: chosen.sha256
      });
      navigate(`/releases/${id}/notes`);
    } catch (err) {
      setError((err as Error).message || 'Failed to attach installer.');
    } finally {
      setSaving(false);
    }
  }

  const wizardSteps = [
    { label: 'Details', to: `/releases/${id}/edit` },
    { label: 'Installer', to: `/releases/${id}/installer` },
    { label: 'Release notes', to: `/releases/${id}/notes` },
    { label: 'Review', to: `/releases/${id}/review` }
  ];

  if (loading) return <SkeletonCard />;
  if (!release) {
    return <Alert error icon="error">Draft release not found.</Alert>;
  }

  return (
    <div className="space-y-6 max-w-3xl">
      <div>
        <h1 className="text-title-mobile md:text-title text-navy">Select verified installer</h1>
        <p className="text-meta text-secondary tabular-nums">Release v{release.version} (Build {release.build})</p>
      </div>

      <Stepper currentStep={2} steps={wizardSteps} onNavigate={(to) => navigate(to)} />

      {error ? (
        <Alert icon="error" error>
          {error}
        </Alert>
      ) : null}

      {installers.length === 0 ? (
        <div className="p-6 rounded-card border border-border-subtle bg-card space-y-3">
          <Icon name="build" size={24} />
          <h2 className="text-subsection text-navy">No verified installers uploaded yet</h2>
          <p className="text-meta text-secondary">
            Run the release command on the developer PC so a signed installer with SHA-256 checksum appears here.
          </p>
          <code className="block p-3 rounded-control border border-border-subtle bg-white text-[13px] text-navy tabular-nums">
            dart run tools/license_admin/bin/release.dart --version {release.version}
          </code>
        </div>
      ) : (
        <div className="space-y-3" role="radiogroup" aria-label="Verified installers">
          {installers.map((inst) => {
            const active = selectedId === inst.id;
            return (
              <label
                key={inst.id}
                className={`block p-4 rounded-card border cursor-pointer transition-colors ${
                  active ? 'bg-cyan-soft border-[1.5px] border-navy' : 'bg-white border-border-subtle hover:bg-card'
                }`}
              >
                <div className="flex items-start gap-3">
                  <input
                    type="radio"
                    name="installer"
                    value={inst.id}
                    checked={active}
                    onChange={() => setSelectedId(inst.id)}
                    className="mt-1 w-4 h-4 accent-navy"
                  />
                  <div className="flex-1 min-w-0 space-y-1">
                    <div className="flex flex-wrap items-center justify-between gap-2">
                      <span className="font-semibold text-navy tabular-nums">{inst.fileName}</span>
                      <Badge highlight={active}>{inst.size}</Badge>
                    </div>
                    <p className="text-[13px] text-secondary tabular-nums">Verified {inst.verifiedAt}</p>
                    <p className="text-[12px] text-secondary break-all tabular-nums">SHA-256: {inst.sha256}</p>
                  </div>
                </div>
              </label>
            );
          })}
        </div>
      )}

      {showUploadVariant ? (
        <div className="p-4 rounded-card border border-border-subtle bg-card space-y-3">
          <div className="text-meta font-semibold text-navy">Direct browser upload (future flag preview)</div>
          <div className="flex flex-wrap items-center gap-3">
            <Button
              type="button"
              onClick={() => {
                setUploadDemoState('uploading');
                setTimeout(() => setUploadDemoState('done'), 600);
              }}
            >
              Simulate installer upload
            </Button>
            <span className="text-meta text-secondary">
              {uploadDemoState === 'uploading' ? 'Verifying SHA-256...' : uploadDemoState === 'done' ? 'Verified (mock)' : 'Idle'}
            </span>
          </div>
        </div>
      ) : null}

      <div className="flex flex-wrap items-center justify-between gap-3 pt-2 border-t border-border-subtle">
        <Button type="button" onClick={() => navigate(`/releases/${id}/edit`)}>
          ← Back to Details
        </Button>
        <Button type="button" variant="cta" busy={saving} disabled={installers.length === 0} onClick={handleNext}>
          <span>{saving ? 'Attaching...' : 'Save & Continue to Notes'}</span>
        </Button>
      </div>
    </div>
  );
}
