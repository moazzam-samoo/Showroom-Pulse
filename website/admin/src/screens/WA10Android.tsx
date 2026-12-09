import { useEffect, useState } from 'react';
import { Alert, Badge, Button, Icon, SkeletonCard, useToast } from '../components/AdminUI';
import { mockAndroidRepo } from '../data/mock';
import type { AndroidStatus } from '../data/types';

export function WA10Android() {
  const { showToast } = useToast();
  const [loading, setLoading] = useState(true);
  const [saving, setSaving] = useState(false);
  const [playUrl, setPlayUrl] = useState('');
  const [status, setStatus] = useState<AndroidStatus>('comingSoon');
  const [updatedAt, setUpdatedAt] = useState('');

  useEffect(() => {
    mockAndroidRepo.getConfig().then((cfg) => {
      setPlayUrl(cfg.playUrl);
      setStatus(cfg.status);
      setUpdatedAt(cfg.updatedAt);
      setLoading(false);
    });
  }, []);

  async function handlePublish() {
    setSaving(true);
    const updated = await mockAndroidRepo.publish({ playUrl: playUrl.trim(), status });
    setUpdatedAt(updated.updatedAt);
    setSaving(false);
    showToast('Android availability published');
  }

  if (loading) return <SkeletonCard />;

  return (
    <div className="space-y-6">
      <div className="flex flex-wrap items-center justify-between gap-2">
        <div>
          <h1 className="text-title-mobile md:text-title text-navy">Android / Google Play</h1>
          <p className="text-meta text-secondary">Control Play Store badge visibility across Home, Download, and Install guide.</p>
        </div>
        <span className="text-meta text-secondary tabular-nums">Updated: {updatedAt}</span>
      </div>

      <div className="grid grid-cols-1 lg:grid-cols-2 gap-6 items-start">
        <section className="p-5 rounded-card border border-border-subtle bg-white space-y-5">
          <div className="space-y-1.5">
            <label htmlFor="play-url" className="block text-meta font-semibold text-navy">
              Google Play listing URL
            </label>
            <div className="flex flex-wrap gap-2">
              <input
                id="play-url"
                type="url"
                value={playUrl}
                onChange={(e) => setPlayUrl(e.target.value)}
                className="flex-1 min-w-[200px] min-h-[44px] px-3.5 rounded-control border-[1.5px] border-border-control text-body text-navy"
              />
              <a
                href={playUrl || '#'}
                target="_blank"
                rel="noopener noreferrer"
                className="inline-flex items-center gap-1.5 min-h-[44px] px-3.5 rounded-control border border-navy font-semibold text-navy no-underline hover:bg-card"
              >
                <Icon name="open_in_new" />
                <span>Test link</span>
              </a>
            </div>
          </div>

          <fieldset className="space-y-2">
            <legend className="text-meta font-semibold text-navy">Availability status</legend>
            {(
              [
                { value: 'comingSoon', label: 'Coming soon', desc: 'Hides Play badge and displays "coming soon" text.' },
                { value: 'available', label: 'Available', desc: 'Shows the official Google Play badge and live Play link.' },
                { value: 'unavailable', label: 'Temporarily unavailable', desc: 'Hides Play badge and displays maintenance notice.' }
              ] as const
            ).map((opt) => (
              <label
                key={opt.value}
                className={`flex items-start gap-3 p-3.5 rounded-card border cursor-pointer ${
                  status === opt.value ? 'bg-cyan-soft border-[1.5px] border-navy' : 'bg-white border-border-subtle hover:bg-card'
                }`}
              >
                <input
                  type="radio"
                  name="android-status"
                  value={opt.value}
                  checked={status === opt.value}
                  onChange={() => setStatus(opt.value)}
                  className="mt-1 accent-navy"
                />
                <div>
                  <div className="font-semibold text-navy">{opt.label}</div>
                  <div className="text-[13px] text-secondary">{opt.desc}</div>
                </div>
              </label>
            ))}
          </fieldset>

          <Button type="button" variant="cta" busy={saving} onClick={handlePublish}>
            <span>{saving ? 'Publishing...' : 'Publish settings'}</span>
          </Button>
        </section>

        {/* Live public website preview */}
        <aside className="p-5 rounded-card border border-border-subtle bg-card space-y-4">
          <div className="text-meta font-semibold text-secondary">Live Home &amp; Download Preview</div>
          <div className="p-4 rounded-card border border-border-subtle bg-white space-y-3">
            <div className="flex items-center justify-between">
              <span className="font-semibold text-navy">Android Owner Companion</span>
              <Badge highlight={status === 'available'}>{status}</Badge>
            </div>
            {status === 'available' ? (
              <div className="space-y-2">
                <p className="text-meta text-secondary">Pair your phone by QR from Windows Settings → Cloud.</p>
                <img src="/shared/assets/google-play-badge.svg" alt="Get it on Google Play" width={168} height={50} />
              </div>
            ) : status === 'unavailable' ? (
              <Alert icon="info">Temporarily unavailable while an update prepares for Google Play.</Alert>
            ) : (
              <p className="text-meta text-secondary">Android owner companion app coming soon to Google Play.</p>
            )}
          </div>
        </aside>
      </div>
    </div>
  );
}
