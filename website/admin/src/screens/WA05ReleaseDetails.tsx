import React, { useEffect, useState } from 'react';
import { useNavigate, useParams } from 'react-router-dom';
import { Alert, Button, SkeletonCard, Stepper } from '../components/AdminUI';
import { mockReleaseRepo } from '../data/mock';
import { isValidSemver } from '../lib/format';

const NEW_DRAFT_KEY = 'sp_admin_new_release_form';

export function WA05ReleaseDetails() {
  const { id = 'new' } = useParams();
  const isNew = id === 'new';
  const navigate = useNavigate();

  const [loading, setLoading] = useState(!isNew);
  const [saving, setSaving] = useState(false);
  const [error, setError] = useState('');

  const [version, setVersion] = useState('1.0.8');
  const [build, setBuild] = useState('8');
  const [title, setTitle] = useState('Showroom Pulse v1.0.8');
  const [minBuild, setMinBuild] = useState('3');

  useEffect(() => {
    if (isNew) {
      try {
        const saved = window.sessionStorage.getItem(NEW_DRAFT_KEY);
        if (saved) {
          const parsed = JSON.parse(saved) as { version?: string; build?: string; title?: string; minBuild?: string };
          if (parsed.version !== undefined) setVersion(parsed.version);
          if (parsed.build !== undefined) setBuild(parsed.build);
          if (parsed.title !== undefined) setTitle(parsed.title);
          if (parsed.minBuild !== undefined) setMinBuild(parsed.minBuild);
        }
      } catch {
        // Ignore storage error
      }
      setLoading(false);
      return;
    }

    setLoading(true);
    mockReleaseRepo.getById(id).then((rel) => {
      if (rel) {
        setVersion(rel.version);
        setBuild(String(rel.build));
        setTitle(rel.title);
        setMinBuild(String(rel.minimumSupportedBuild));
      } else {
        setError('Release draft not found.');
      }
      setLoading(false);
    });
  }, [id, isNew]);

  // Persist unsaved form changes across reloads while id === 'new'
  useEffect(() => {
    if (!isNew) return;
    try {
      window.sessionStorage.setItem(NEW_DRAFT_KEY, JSON.stringify({ version, build, title, minBuild }));
    } catch {
      // Ignore storage error
    }
  }, [isNew, version, build, title, minBuild]);

  async function handleNext(e: React.FormEvent) {
    e.preventDefault();
    setError('');

    if (!isValidSemver(version)) {
      setError('Version must be semantic format like 1.0.8.');
      return;
    }
    const buildNum = Number(build);
    const minNum = Number(minBuild);
    if (!Number.isInteger(buildNum) || buildNum <= 0) {
      setError('Build number must be a positive whole number.');
      return;
    }
    if (!Number.isInteger(minNum) || minNum <= 0 || minNum > buildNum) {
      setError('Minimum supported build must be between 1 and the current build number.');
      return;
    }
    if (!title.trim()) {
      setError('Enter a release title.');
      return;
    }

    setSaving(true);
    try {
      const saved = await mockReleaseRepo.saveDraft({
        id: isNew ? undefined : id,
        version: version.trim(),
        build: buildNum,
        title: title.trim(),
        minimumSupportedBuild: minNum
      });
      if (isNew) {
        try {
          window.sessionStorage.removeItem(NEW_DRAFT_KEY);
        } catch {
          // Ignore
        }
      }
      navigate(`/releases/${saved.id}/installer`);
    } catch (err) {
      setError((err as Error).message || 'Could not save release details.');
    } finally {
      setSaving(false);
    }
  }

  const wizardSteps = [
    { label: 'Details', to: `/releases/${id}/edit` },
    { label: 'Installer', to: isNew ? undefined : `/releases/${id}/installer` },
    { label: 'Release notes', to: isNew ? undefined : `/releases/${id}/notes` },
    { label: 'Review', to: isNew ? undefined : `/releases/${id}/review` }
  ];

  if (loading) return <SkeletonCard />;

  return (
    <div className="space-y-6 max-w-3xl">
      <div>
        <h1 className="text-title-mobile md:text-title text-navy">{isNew ? 'New Windows release' : `Edit v${version}`}</h1>
        <p className="text-meta text-secondary">Step 1 · Enter release version, build number, and upgrade floor.</p>
      </div>

      <Stepper currentStep={1} steps={wizardSteps} onNavigate={(to) => navigate(to)} />

      {error ? (
        <Alert icon="error" error>
          {error}
        </Alert>
      ) : null}

      <form onSubmit={handleNext} className="p-5 rounded-card border border-border-subtle bg-white space-y-4">
        <div className="grid grid-cols-1 sm:grid-cols-2 gap-4">
          <div className="space-y-1.5">
            <label htmlFor="rel-version" className="block text-meta font-semibold text-navy">
              Version
            </label>
            <input
              id="rel-version"
              type="text"
              value={version}
              onChange={(e) => setVersion(e.target.value)}
              className="w-full min-h-[44px] px-3.5 rounded-control border-[1.5px] border-border-control bg-white text-body text-navy tabular-nums"
              placeholder="1.0.8"
            />
          </div>

          <div className="space-y-1.5">
            <label htmlFor="rel-build" className="block text-meta font-semibold text-navy">
              Build number
            </label>
            <input
              id="rel-build"
              type="number"
              value={build}
              onChange={(e) => setBuild(e.target.value)}
              className="w-full min-h-[44px] px-3.5 rounded-control border-[1.5px] border-border-control bg-white text-body text-navy tabular-nums"
            />
          </div>
        </div>

        <div className="space-y-1.5">
          <label htmlFor="rel-title" className="block text-meta font-semibold text-navy">
            Release title
          </label>
          <input
            id="rel-title"
            type="text"
            value={title}
            onChange={(e) => setTitle(e.target.value)}
            className="w-full min-h-[44px] px-3.5 rounded-control border-[1.5px] border-border-control bg-white text-body text-navy"
          />
        </div>

        <div className="space-y-1.5">
          <label htmlFor="rel-min-build" className="block text-meta font-semibold text-navy">
            Minimum supported build
          </label>
          <input
            id="rel-min-build"
            type="number"
            value={minBuild}
            onChange={(e) => setMinBuild(e.target.value)}
            className="w-full min-h-[44px] px-3.5 rounded-control border-[1.5px] border-border-control bg-white text-body text-navy tabular-nums"
          />
          <p className="text-[13px] text-secondary">Builds below this require a full setup download instead of incremental prompt.</p>
        </div>

        <div className="flex flex-wrap items-center justify-between gap-3 pt-2 border-t border-border-subtle">
          <Button type="button" variant="secondary" onClick={() => navigate('/releases')}>
            Cancel
          </Button>
          <Button type="submit" variant="cta" busy={saving}>
            <span>{saving ? 'Saving...' : 'Save & Continue to Installer'}</span>
          </Button>
        </div>
      </form>
    </div>
  );
}
