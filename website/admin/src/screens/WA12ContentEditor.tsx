import { useEffect, useState } from 'react';
import { useNavigate, useParams } from 'react-router-dom';
import { Alert, Badge, Button, SkeletonCard, useToast } from '../components/AdminUI';
import { mockContentRepo } from '../data/mock';
import type { ContentPage } from '../data/types';
import { getStateFlag } from '../lib/format';

export function WA12ContentEditor() {
  const { page: slug = 'home' } = useParams();
  const navigate = useNavigate();
  const { showToast } = useToast();

  const [loading, setLoading] = useState(true);
  const [pageData, setPageData] = useState<ContentPage | null>(null);
  const [previewMode, setPreviewMode] = useState<'desktop' | 'phone'>('desktop');
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState('');

  useEffect(() => {
    setLoading(true);
    mockContentRepo.getPage(slug).then((p) => {
      setPageData(p);
      setLoading(false);
    });
  }, [slug]);

  async function handleSaveDraft() {
    if (!pageData) return;
    setError('');
    setBusy(true);
    const updated = await mockContentRepo.saveDraft(pageData);
    setPageData(updated);
    setBusy(false);
    showToast('Draft saved');
  }

  async function handlePublish() {
    if (!pageData) return;
    setError('');
    if (getStateFlag() === 'conflict') {
      setError('Another change was published while editing. Reload before publishing.');
      return;
    }
    setBusy(true);
    await mockContentRepo.saveDraft(pageData);
    const published = await mockContentRepo.publish(pageData.slug);
    setPageData(published);
    setBusy(false);
    showToast(`${published.title} published`);
  }

  async function handleDiscard() {
    if (!pageData) return;
    setBusy(true);
    const restored = await mockContentRepo.discardDraft(pageData.slug);
    setPageData(restored);
    setBusy(false);
    showToast('Draft discarded');
  }

  if (loading) return <SkeletonCard />;
  if (!pageData) return <Alert error icon="error">Page not found.</Alert>;

  return (
    <div className="space-y-6">
      <div className="flex flex-wrap items-center justify-between gap-3">
        <div className="flex items-center gap-2.5">
          <h1 className="text-title-mobile md:text-title text-navy">{pageData.title}</h1>
          <Badge highlight={pageData.status === 'Published'}>{pageData.status}</Badge>
        </div>
        <Button type="button" variant="secondary" onClick={() => navigate('/content')}>
          ← All pages
        </Button>
      </div>

      {error ? (
        <Alert icon="error" error>
          {error}
        </Alert>
      ) : null}

      <div className="grid grid-cols-1 lg:grid-cols-2 gap-6 items-start">
        <section className="p-5 rounded-card border border-border-subtle bg-white space-y-4">
          <div className="space-y-1.5">
            <label htmlFor="ce-headline" className="block text-meta font-semibold text-navy">
              Headline
            </label>
            <input
              id="ce-headline"
              type="text"
              value={pageData.headline}
              onChange={(e) => setPageData({ ...pageData, headline: e.target.value })}
              className="w-full min-h-[44px] px-3.5 rounded-control border-[1.5px] border-border-control text-body text-navy"
            />
          </div>

          <div className="space-y-1.5">
            <label htmlFor="ce-subline" className="block text-meta font-semibold text-navy">
              Sub-line
            </label>
            <textarea
              id="ce-subline"
              rows={2}
              value={pageData.subLine}
              onChange={(e) => setPageData({ ...pageData, subLine: e.target.value })}
              className="w-full p-3 rounded-control border-[1.5px] border-border-control text-meta text-navy"
            />
          </div>

          <div className="grid grid-cols-1 sm:grid-cols-2 gap-3">
            <div className="space-y-1.5">
              <label htmlFor="ce-cta1" className="block text-meta font-semibold text-navy">
                Primary button
              </label>
              <input
                id="ce-cta1"
                type="text"
                value={pageData.primaryCta}
                onChange={(e) => setPageData({ ...pageData, primaryCta: e.target.value })}
                className="w-full min-h-[44px] px-3.5 rounded-control border-[1.5px] border-border-control text-meta text-navy"
              />
            </div>
            <div className="space-y-1.5">
              <label htmlFor="ce-cta2" className="block text-meta font-semibold text-navy">
                Secondary button
              </label>
              <input
                id="ce-cta2"
                type="text"
                value={pageData.secondaryCta}
                onChange={(e) => setPageData({ ...pageData, secondaryCta: e.target.value })}
                className="w-full min-h-[44px] px-3.5 rounded-control border-[1.5px] border-border-control text-meta text-navy"
              />
            </div>
          </div>

          {pageData.sections.map((sec, idx) => (
            <div key={sec.id} className="p-3.5 rounded-control border border-border-subtle bg-card space-y-2">
              <label htmlFor={`sec-h-${sec.id}`} className="block text-[13px] font-semibold text-navy">
                Section {idx + 1} heading
              </label>
              <input
                id={`sec-h-${sec.id}`}
                type="text"
                value={sec.heading}
                onChange={(e) => {
                  const next = [...pageData.sections];
                  next[idx] = { ...sec, heading: e.target.value };
                  setPageData({ ...pageData, sections: next });
                }}
                className="w-full min-h-[44px] px-3 rounded-control border border-border-control bg-white text-meta text-navy"
              />
              <textarea
                rows={2}
                aria-label={`Section ${idx + 1} text`}
                value={sec.body}
                onChange={(e) => {
                  const next = [...pageData.sections];
                  next[idx] = { ...sec, body: e.target.value };
                  setPageData({ ...pageData, sections: next });
                }}
                className="w-full p-2.5 rounded-control border border-border-control bg-white text-meta text-navy"
              />
            </div>
          ))}

          <div className="flex flex-wrap gap-2 pt-2 border-t border-border-subtle">
            <Button type="button" busy={busy} onClick={handleSaveDraft}>
              Save draft
            </Button>
            <Button type="button" variant="cta" busy={busy} onClick={handlePublish}>
              Publish
            </Button>
            <Button type="button" variant="secondary" busy={busy} onClick={handleDiscard}>
              Discard draft
            </Button>
          </div>
        </section>

        {/* Live Desktop / Phone preview */}
        <aside className="p-5 rounded-card border border-border-subtle bg-card space-y-4">
          <div className="flex items-center justify-between border-b border-border-subtle">
            <span className="text-meta font-semibold text-secondary pb-2">Live preview</span>
            <div className="flex gap-2">
              <button
                type="button"
                onClick={() => setPreviewMode('desktop')}
                className={`min-h-[40px] px-3 text-meta ${
                  previewMode === 'desktop' ? 'admin-tab-active' : 'text-secondary font-medium'
                }`}
              >
                Desktop
              </button>
              <button
                type="button"
                onClick={() => setPreviewMode('phone')}
                className={`min-h-[40px] px-3 text-meta ${
                  previewMode === 'phone' ? 'admin-tab-active' : 'text-secondary font-medium'
                }`}
              >
                Phone
              </button>
            </div>
          </div>

          <div
            className={`mx-auto rounded-card border border-border-subtle bg-white p-5 space-y-3 transition-all ${
              previewMode === 'phone' ? 'max-w-[320px]' : 'w-full'
            }`}
          >
            <h2 className="text-section text-cyan-ink">{pageData.headline}</h2>
            <p className="text-meta text-secondary">{pageData.subLine}</p>
            <div className={`flex gap-2 ${previewMode === 'phone' ? 'flex-col' : 'flex-wrap'}`}>
              <span className="inline-flex items-center justify-center min-h-[40px] px-4 rounded-control bg-cyan-soft border border-cyan-ink text-meta font-semibold text-navy">
                {pageData.primaryCta}
              </span>
              <span className="inline-flex items-center justify-center min-h-[40px] px-4 rounded-control bg-card border border-border-control text-meta font-semibold text-navy">
                {pageData.secondaryCta}
              </span>
            </div>
            <div className="pt-2 border-t border-border-subtle space-y-2">
              {pageData.sections.map((s) => (
                <div key={s.id}>
                  <div className="font-semibold text-meta text-navy">{s.heading}</div>
                  <div className="text-[13px] text-secondary">{s.body}</div>
                </div>
              ))}
            </div>
          </div>
        </aside>
      </div>
    </div>
  );
}
