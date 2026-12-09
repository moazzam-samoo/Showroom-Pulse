import { useEffect, useState } from 'react';
import { Link } from 'react-router-dom';
import { Badge, Icon, SkeletonCard } from '../components/AdminUI';
import { mockContentRepo } from '../data/mock';
import type { ContentPage } from '../data/types';

export function WA11ContentList() {
  const [loading, setLoading] = useState(true);
  const [pages, setPages] = useState<ContentPage[]>([]);

  useEffect(() => {
    mockContentRepo.listPages().then((list) => {
      setPages(list);
      setLoading(false);
    });
  }, []);

  if (loading) return <SkeletonCard />;

  return (
    <div className="space-y-5">
      <div>
        <h1 className="text-title-mobile md:text-title text-navy">Website content</h1>
        <p className="text-meta text-secondary">Edit structured copy on key public pages with live desktop and mobile previews.</p>
      </div>

      <div className="grid grid-cols-1 md:grid-cols-2 gap-4">
        {pages.map((p) => (
          <article key={p.slug} className="p-5 rounded-card border border-border-subtle bg-white flex flex-col justify-between gap-3">
            <div className="space-y-1.5">
              <div className="flex items-center justify-between gap-2">
                <h2 className="text-subsection text-navy">{p.title}</h2>
                <Badge highlight={p.status === 'Published'}>{p.status}</Badge>
              </div>
              <p className="text-meta text-secondary line-clamp-2">{p.headline}</p>
              <p className="text-[13px] text-secondary tabular-nums">Last updated: {p.updatedAt}</p>
            </div>
            <div>
              <Link
                to={`/content/${p.slug}`}
                className="inline-flex items-center gap-1.5 min-h-[44px] px-4 rounded-control border border-navy font-semibold text-navy hover:bg-card"
              >
                <Icon name="edit_note" />
                <span>Edit page</span>
              </Link>
            </div>
          </article>
        ))}
      </div>
    </div>
  );
}
