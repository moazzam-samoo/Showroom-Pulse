import { useEffect, useState } from 'react';
import { Alert, Badge, Button, SkeletonCard, useToast } from '../components/AdminUI';
import { mockMediaRepo } from '../data/mock';
import type { MediaItem } from '../data/types';

export function WA13Media() {
  const { showToast } = useToast();
  const [loading, setLoading] = useState(true);
  const [media, setMedia] = useState<MediaItem[]>([]);
  const [error, setError] = useState('');

  async function load() {
    setLoading(true);
    const list = await mockMediaRepo.list();
    setMedia(list);
    setLoading(false);
  }

  useEffect(() => {
    load();
  }, []);

  async function handleRemove(item: MediaItem) {
    setError('');
    try {
      await mockMediaRepo.remove(item.id);
      setMedia((prev) => prev.filter((m) => m.id !== item.id));
      showToast(`Removed ${item.filename}`);
    } catch (err) {
      setError((err as Error).message || 'Cannot remove image.');
    }
  }

  async function handleReplace(item: MediaItem) {
    setError('');
    const nextAlt = `${item.alt.replace(' (updated)', '')} (updated)`;
    const updated = await mockMediaRepo.replace(item.id, nextAlt);
    setMedia((prev) => prev.map((m) => (m.id === updated.id ? updated : m)));
    showToast(`Updated ${item.filename}`);
  }

  if (loading) return <SkeletonCard />;

  return (
    <div className="space-y-5">
      <div className="flex flex-wrap items-center justify-between gap-3">
        <div>
          <h1 className="text-title-mobile md:text-title text-navy">Media library</h1>
          <p className="text-meta text-secondary">Local WebP screenshots used by the public website. Images in active use cannot be deleted.</p>
        </div>
        <div className="flex flex-wrap gap-2">
          <Button type="button" onClick={() => setError('Unsupported file type: upload .webp, .png, or .svg images only.')}>
            Test invalid file
          </Button>
          <Button type="button" onClick={() => setError('File too large: keep website images under 2 MB.')}>
            Test too-large
          </Button>
        </div>
      </div>

      {error ? (
        <Alert icon="error" error>
          {error}
        </Alert>
      ) : null}

      <div className="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-3 gap-4">
        {media.map((item) => (
          <article key={item.id} className="rounded-card border border-border-subtle bg-white overflow-hidden flex flex-col justify-between">
            <div>
              <div className="bg-card border-b border-border-subtle h-44 flex items-center justify-center overflow-hidden">
                <img src={item.url} alt={item.alt} className="max-h-full w-auto object-contain" />
              </div>
              <div className="p-4 space-y-2">
                <div className="flex items-center justify-between gap-2">
                  <span className="font-semibold text-navy truncate">{item.filename}</span>
                  <span className="text-[12px] text-secondary tabular-nums">{item.dimensions}</span>
                </div>
                <p className="text-[13px] text-secondary">{item.alt}</p>
                <div className="flex flex-wrap gap-1.5 pt-1">
                  {item.usedOn.length > 0 ? (
                    item.usedOn.map((u) => <Badge key={u}>{u}</Badge>)
                  ) : (
                    <Badge highlight>Unused</Badge>
                  )}
                </div>
              </div>
            </div>

            <div className="px-4 pb-4 flex flex-wrap gap-2">
              <Button type="button" onClick={() => handleReplace(item)}>
                Replace alt
              </Button>
              <Button
                type="button"
                variant="danger"
                onClick={() => handleRemove(item)}
                title={item.usedOn.length > 0 ? 'Blocked while in use' : 'Remove unused image'}
              >
                Remove
              </Button>
            </div>
          </article>
        ))}
      </div>
    </div>
  );
}
