import { useEffect, useState } from 'react';
import { Link, useNavigate } from 'react-router-dom';
import { Badge, Button, Icon, ServiceError, SkeletonCard } from '../components/AdminUI';
import { mockActivityRepo, mockAndroidRepo, mockContentRepo, mockReleaseRepo } from '../data/mock';
import type { ActivityItem, AndroidConfig, ContentPage, Release } from '../data/types';
import { getStateFlag } from '../lib/format';

export function WA03Dashboard() {
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState(false);
  const [releases, setReleases] = useState<Release[]>([]);
  const [android, setAndroid] = useState<AndroidConfig | null>(null);
  const [pages, setPages] = useState<ContentPage[]>([]);
  const [activity, setActivity] = useState<ActivityItem[]>([]);
  const navigate = useNavigate();

  async function load() {
    setLoading(true);
    setError(false);
    if (getStateFlag() === 'error') {
      setLoading(false);
      setError(true);
      return;
    }
    try {
      const [rels, andr, pgs, acts] = await Promise.all([
        mockReleaseRepo.list(),
        mockAndroidRepo.getConfig(),
        mockContentRepo.listPages(),
        mockActivityRepo.list()
      ]);
      setReleases(rels);
      setAndroid(andr);
      setPages(pgs);
      setActivity(acts.slice(0, 4));
    } catch {
      setError(true);
    } finally {
      setLoading(false);
    }
  }

  useEffect(() => {
    load();
  }, []);

  if (loading) {
    return (
      <div className="space-y-4">
        <SkeletonCard />
        <div className="grid grid-cols-1 md:grid-cols-2 gap-4">
          <SkeletonCard />
          <SkeletonCard />
        </div>
      </div>
    );
  }

  if (error) {
    return <ServiceError onRetry={load} />;
  }

  const liveRelease = releases.find((r) => r.status === 'Published') || releases[0];
  const draftReleases = releases.filter((r) => r.status === 'Draft');
  const draftPages = pages.filter((p) => p.status === 'Draft');

  return (
    <div className="space-y-6">
      <div className="flex flex-wrap items-center justify-between gap-3">
        <div>
          <h1 className="text-title-mobile md:text-title text-navy">Dashboard</h1>
          <p className="text-meta text-secondary">Live site status, drafts waiting for action, and recent updates.</p>
        </div>
        <Button variant="cta" onClick={() => navigate('/releases/new/edit')}>
          <Icon name="add" />
          <span>New Windows release</span>
        </Button>
      </div>

      {/* Top status cards */}
      <div className="grid grid-cols-1 md:grid-cols-2 gap-4">
        <article className="p-5 rounded-card border border-border-subtle bg-white space-y-3">
          <div className="flex items-center justify-between gap-2">
            <span className="text-meta font-semibold text-secondary">Current live Windows release</span>
            <Badge highlight>{liveRelease ? liveRelease.status : 'None'}</Badge>
          </div>
          {liveRelease ? (
            <>
              <div className="text-section text-navy tabular-nums">v{liveRelease.version}</div>
              <div className="text-meta text-secondary tabular-nums">
                Build {liveRelease.build} · {liveRelease.fileName || 'No installer'} · {liveRelease.size || '—'}
              </div>
              <div className="flex flex-wrap gap-2 pt-1">
                <Link
                  to={`/releases/${liveRelease.id}`}
                  className="inline-flex items-center min-h-[44px] px-3 rounded-control border border-border-control text-meta font-semibold text-navy hover:bg-card"
                >
                  Inspect release
                </Link>
                <a
                  href="/download/"
                  target="_blank"
                  rel="noopener noreferrer"
                  className="inline-flex items-center min-h-[44px] px-3 text-meta font-semibold text-cyan-ink hover:text-navy"
                >
                  Open public card →
                </a>
              </div>
            </>
          ) : null}
        </article>

        <article className="p-5 rounded-card border border-border-subtle bg-white space-y-3">
          <div className="flex items-center justify-between gap-2">
            <span className="text-meta font-semibold text-secondary">Android / Google Play status</span>
            <Badge>{android?.status || 'comingSoon'}</Badge>
          </div>
          <div className="text-subsection text-navy">
            {android?.status === 'available'
              ? 'Listed on Google Play'
              : android?.status === 'unavailable'
              ? 'Temporarily unavailable'
              : 'Coming soon on Google Play'}
          </div>
          <p className="text-meta text-secondary truncate">{android?.playUrl}</p>
          <div>
            <Link
              to="/android"
              className="inline-flex items-center min-h-[44px] px-3 rounded-control border border-border-control text-meta font-semibold text-navy hover:bg-card"
            >
              Manage Android status
            </Link>
          </div>
        </article>
      </div>

      {/* Drafts needing action */}
      <section className="p-5 rounded-card border border-border-subtle bg-card space-y-3">
        <h2 className="text-subsection text-navy">Drafts needing action</h2>
        <div className="grid grid-cols-1 md:grid-cols-2 gap-3">
          {draftReleases.map((r) => (
            <div key={r.id} className="p-4 rounded-card border border-border-subtle bg-white flex items-center justify-between gap-3">
              <div>
                <div className="font-semibold text-navy tabular-nums">Release v{r.version}</div>
                <div className="text-meta text-secondary">Build {r.build} · {r.installerId ? 'Installer attached' : 'No installer yet'}</div>
              </div>
              <Link
                to={`/releases/${r.id}/edit`}
                className="inline-flex items-center min-h-[44px] px-3 rounded-control border border-cyan-ink bg-cyan-soft text-meta font-semibold text-navy"
              >
                Continue
              </Link>
            </div>
          ))}
          {draftPages.map((p) => (
            <div key={p.slug} className="p-4 rounded-card border border-border-subtle bg-white flex items-center justify-between gap-3">
              <div>
                <div className="font-semibold text-navy">{p.title}</div>
                <div className="text-meta text-secondary">Unpublished page edits · {p.updatedAt}</div>
              </div>
              <Link
                to={`/content/${p.slug}`}
                className="inline-flex items-center min-h-[44px] px-3 rounded-control border border-border-control bg-white text-meta font-semibold text-navy hover:bg-card"
              >
                Edit
              </Link>
            </div>
          ))}
        </div>
      </section>

      {/* Recent activity */}
      <section className="p-5 rounded-card border border-border-subtle bg-white space-y-3">
        <div className="flex items-center justify-between">
          <h2 className="text-subsection text-navy">Recent activity</h2>
          <Link to="/activity" className="text-meta font-semibold text-cyan-ink hover:text-navy">
            View all →
          </Link>
        </div>
        <ul className="divide-y divide-border-subtle">
          {activity.map((item) => (
            <li key={item.id} className="py-3 flex flex-wrap items-center justify-between gap-2">
              <div>
                <div className="font-medium text-navy">{item.title}</div>
                <div className="text-meta text-secondary">{item.details}</div>
              </div>
              <span className="text-meta text-secondary tabular-nums">{item.at}</span>
            </li>
          ))}
        </ul>
      </section>
    </div>
  );
}
