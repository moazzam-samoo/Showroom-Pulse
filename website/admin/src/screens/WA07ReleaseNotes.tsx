import { useEffect, useState } from 'react';
import { useNavigate, useParams } from 'react-router-dom';
import { Alert, Badge, Button, SkeletonCard, Stepper } from '../components/AdminUI';
import { mockReleaseRepo } from '../data/mock';
import type { Release } from '../data/types';

function linesToArray(raw: string): string[] {
  return raw
    .split('\n')
    .map((l) => l.trim())
    .filter(Boolean);
}

export function WA07ReleaseNotes() {
  const { id = '' } = useParams();
  const navigate = useNavigate();

  const [loading, setLoading] = useState(true);
  const [release, setRelease] = useState<Release | null>(null);
  const [summary, setSummary] = useState('');
  const [whatsNew, setWhatsNew] = useState('');
  const [fixes, setFixes] = useState('');
  const [beforeUpdating, setBeforeUpdating] = useState('');
  const [saveState, setSaveState] = useState<'Saved' | 'Unsaved' | 'Saving'>('Saved');
  const [error, setError] = useState('');

  useEffect(() => {
    mockReleaseRepo.getById(id).then((rel) => {
      if (rel) {
        setRelease(rel);
        setSummary(rel.summary || '');
        setWhatsNew((rel.whatsNew || []).join('\n'));
        setFixes((rel.fixes || []).join('\n'));
        setBeforeUpdating((rel.beforeUpdating || []).join('\n'));
      } else {
        setError('Release draft not found.');
      }
      setLoading(false);
    });
  }, [id]);

  function markDirty(setter: (val: string) => void, val: string) {
    setter(val);
    setSaveState('Unsaved');
  }

  async function saveDraftOnly(): Promise<boolean> {
    setError('');
    if (!summary.trim()) {
      setError('Enter a short summary for the Windows in-app update prompt.');
      return false;
    }
    setSaveState('Saving');
    try {
      const updated = await mockReleaseRepo.saveDraft({
        id,
        summary: summary.trim(),
        whatsNew: linesToArray(whatsNew),
        fixes: linesToArray(fixes),
        beforeUpdating: linesToArray(beforeUpdating)
      });
      setRelease(updated);
      setSaveState('Saved');
      return true;
    } catch (err) {
      setError((err as Error).message || 'Could not save notes.');
      setSaveState('Unsaved');
      return false;
    }
  }

  async function handleNext() {
    const ok = await saveDraftOnly();
    if (ok) navigate(`/releases/${id}/review`);
  }

  const wizardSteps = [
    { label: 'Details', to: `/releases/${id}/edit` },
    { label: 'Installer', to: `/releases/${id}/installer` },
    { label: 'Release notes', to: `/releases/${id}/notes` },
    { label: 'Review', to: `/releases/${id}/review` }
  ];

  if (loading) return <SkeletonCard />;
  if (!release) return <Alert error icon="error">{error || 'Release not found.'}</Alert>;

  return (
    <div className="space-y-6">
      <div className="flex flex-wrap items-center justify-between gap-3">
        <div>
          <h1 className="text-title-mobile md:text-title text-navy">Release notes</h1>
          <p className="text-meta text-secondary tabular-nums">Release v{release.version} · Plain-text lists (one bullet per line)</p>
        </div>
        <Badge highlight={saveState === 'Saved'}>{saveState}</Badge>
      </div>

      <Stepper currentStep={3} steps={wizardSteps} onNavigate={(to) => navigate(to)} />

      {error ? (
        <Alert icon="error" error>
          {error}
        </Alert>
      ) : null}

      <div className="grid grid-cols-1 lg:grid-cols-2 gap-6 items-start">
        <div className="p-5 rounded-card border border-border-subtle bg-white space-y-4">
          <div className="space-y-1.5">
            <label htmlFor="notes-summary" className="block text-meta font-semibold text-navy">
              Short summary (shown inside Windows Settings → Updates)
            </label>
            <textarea
              id="notes-summary"
              rows={2}
              value={summary}
              onChange={(e) => markDirty(setSummary, e.target.value)}
              className="w-full p-3 rounded-control border-[1.5px] border-border-control bg-white text-body text-navy"
              placeholder="One-sentence summary of what changed."
            />
          </div>

          <div className="space-y-1.5">
            <label htmlFor="notes-new" className="block text-meta font-semibold text-navy">
              What&apos;s new (one line per bullet)
            </label>
            <textarea
              id="notes-new"
              rows={3}
              value={whatsNew}
              onChange={(e) => markDirty(setWhatsNew, e.target.value)}
              className="w-full p-3 rounded-control border-[1.5px] border-border-control bg-white text-meta text-navy"
            />
          </div>

          <div className="space-y-1.5">
            <label htmlFor="notes-fixes" className="block text-meta font-semibold text-navy">
              Fixes (one line per bullet)
            </label>
            <textarea
              id="notes-fixes"
              rows={3}
              value={fixes}
              onChange={(e) => markDirty(setFixes, e.target.value)}
              className="w-full p-3 rounded-control border-[1.5px] border-border-control bg-white text-meta text-navy"
            />
          </div>

          <div className="space-y-1.5">
            <label htmlFor="notes-before" className="block text-meta font-semibold text-navy">
              Before updating
            </label>
            <textarea
              id="notes-before"
              rows={2}
              value={beforeUpdating}
              onChange={(e) => markDirty(setBeforeUpdating, e.target.value)}
              className="w-full p-3 rounded-control border-[1.5px] border-border-control bg-white text-meta text-navy"
            />
          </div>
        </div>

        {/* Live preview */}
        <aside className="p-5 rounded-card border border-border-subtle bg-card space-y-4">
          <div className="text-meta font-semibold text-secondary">Live release note preview</div>
          <div className="p-4 rounded-card border border-border-subtle bg-white space-y-3">
            <div className="font-bold text-subsection text-navy tabular-nums">{release.title}</div>
            <p className="text-meta text-secondary">{summary || 'Summary will appear here.'}</p>
            {linesToArray(whatsNew).length > 0 ? (
              <div>
                <div className="text-[13px] font-semibold text-navy">What&apos;s new</div>
                <ul className="list-disc pl-5 text-[13px] text-secondary space-y-1 mt-1">
                  {linesToArray(whatsNew).map((line, i) => (
                    <li key={i}>{line}</li>
                  ))}
                </ul>
              </div>
            ) : null}
            {linesToArray(fixes).length > 0 ? (
              <div>
                <div className="text-[13px] font-semibold text-navy">Fixes</div>
                <ul className="list-disc pl-5 text-[13px] text-secondary space-y-1 mt-1">
                  {linesToArray(fixes).map((line, i) => (
                    <li key={i}>{line}</li>
                  ))}
                </ul>
              </div>
            ) : null}
          </div>
        </aside>
      </div>

      <div className="flex flex-wrap items-center justify-between gap-3 pt-2 border-t border-border-subtle">
        <Button type="button" onClick={() => navigate(`/releases/${id}/installer`)}>
          ← Back to Installer
        </Button>
        <div className="flex flex-wrap gap-2">
          <Button type="button" busy={saveState === 'Saving'} onClick={saveDraftOnly}>
            Save draft
          </Button>
          <Button type="button" variant="cta" busy={saveState === 'Saving'} onClick={handleNext}>
            Continue to Review →
          </Button>
        </div>
      </div>
    </div>
  );
}
