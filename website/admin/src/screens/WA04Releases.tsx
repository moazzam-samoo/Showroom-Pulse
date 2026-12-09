import { useEffect, useState } from 'react';
import { Link, useNavigate } from 'react-router-dom';
import { Badge, Button, Icon, ServiceError, SkeletonCard } from '../components/AdminUI';
import { mockReleaseRepo } from '../data/mock';
import type { Release, ReleaseStatus } from '../data/types';
import { getStateFlag } from '../lib/format';

const FILTERS: Array<'All' | ReleaseStatus> = ['All', 'Draft', 'Published', 'Previous', 'Withdrawn'];

export function WA04Releases() {
  const [filter, setFilter] = useState<'All' | ReleaseStatus>('All');
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState(false);
  const [releases, setReleases] = useState<Release[]>([]);
  const navigate = useNavigate();
  const stateFlag = getStateFlag();

  async function load() {
    setLoading(true);
    setError(false);
    if (stateFlag === 'error') {
      setLoading(false);
      setError(true);
      return;
    }
    try {
      const list = await mockReleaseRepo.list();
      setReleases(stateFlag === 'empty' ? [] : list);
    } catch {
      setError(true);
    } finally {
      setLoading(false);
    }
  }

  useEffect(() => {
    load();
  }, []);

  const filtered = filter === 'All' ? releases : releases.filter((r) => r.status === filter);

  return (
    <div className="space-y-5">
      <div className="flex flex-wrap items-center justify-between gap-3">
        <div>
          <h1 className="text-title-mobile md:text-title text-navy">Windows releases</h1>
          <p className="text-meta text-secondary">Create drafts, attach verified installers, publish, or withdraw builds.</p>
        </div>
        <Button variant="cta" onClick={() => navigate('/releases/new/edit')}>
          <Icon name="add" />
          <span>New Windows release</span>
        </Button>
      </div>

      {/* Filter tabs (cyan bottom underline only) */}
      <div className="flex flex-wrap gap-2 border-b border-border-subtle" role="tablist" aria-label="Filter releases">
        {FILTERS.map((f) => (
          <button
            key={f}
            type="button"
            role="tab"
            aria-selected={filter === f}
            onClick={() => setFilter(f)}
            className={`min-h-[44px] px-4 text-meta transition-colors ${
              filter === f ? 'admin-tab-active' : 'text-secondary hover:text-navy font-medium'
            }`}
          >
            {f}
          </button>
        ))}
      </div>

      {loading ? (
        <div className="space-y-3">
          <SkeletonCard />
          <SkeletonCard />
        </div>
      ) : error ? (
        <ServiceError onRetry={load} />
      ) : filtered.length === 0 ? (
        <div className="p-8 rounded-card border border-border-subtle bg-white space-y-3">
          <Icon name="rocket_launch" size={24} />
          <h2 className="text-subsection text-navy">No releases match this filter</h2>
          <p className="text-meta text-secondary">Switch filters or create a new draft Windows release.</p>
        </div>
      ) : (
        <>
          {/* Desktop table */}
          <div className="hidden md:block border border-border-subtle rounded-card overflow-x-auto bg-white">
            <table className="w-full text-left text-meta border-collapse">
              <thead>
                <tr className="bg-card text-navy border-b border-border-subtle">
                  <th className="py-3 px-4 font-semibold">Version</th>
                  <th className="py-3 px-4 font-semibold">Build</th>
                  <th className="py-3 px-4 font-semibold">Installer file</th>
                  <th className="py-3 px-4 font-semibold">Date</th>
                  <th className="py-3 px-4 font-semibold">Status</th>
                  <th className="py-3 px-4 font-semibold text-right">Action</th>
                </tr>
              </thead>
              <tbody className="divide-y divide-border-subtle tabular-nums">
                {filtered.map((rel) => (
                  <tr key={rel.id} className="hover:bg-card/50">
                    <td className="py-3 px-4 font-semibold text-navy">v{rel.version}</td>
                    <td className="py-3 px-4 text-secondary">{rel.build}</td>
                    <td className="py-3 px-4 text-secondary">{rel.fileName || 'Not attached'}</td>
                    <td className="py-3 px-4 text-secondary">{rel.date}</td>
                    <td className="py-3 px-4">
                      <Badge highlight={rel.status === 'Published'}>{rel.status}</Badge>
                    </td>
                    <td className="py-3 px-4 text-right">
                      <Link
                        to={rel.status === 'Draft' ? `/releases/${rel.id}/edit` : `/releases/${rel.id}`}
                        className="inline-flex items-center min-h-[38px] px-3 rounded-control border border-border-control text-navy font-semibold hover:bg-card"
                      >
                        {rel.status === 'Draft' ? 'Resume draft' : 'View'}
                      </Link>
                    </td>
                  </tr>
                ))}
              </tbody>
            </table>
          </div>

          {/* Mobile cards */}
          <div className="grid grid-cols-1 gap-3 md:hidden">
            {filtered.map((rel) => (
              <article key={rel.id} className="p-4 rounded-card border border-border-subtle bg-white space-y-2 tabular-nums">
                <div className="flex items-center justify-between gap-2">
                  <span className="text-subsection text-navy">v{rel.version} · Build {rel.build}</span>
                  <Badge highlight={rel.status === 'Published'}>{rel.status}</Badge>
                </div>
                <p className="text-meta text-secondary">{rel.fileName || 'No installer attached'} · {rel.date}</p>
                <div className="pt-1">
                  <Link
                    to={rel.status === 'Draft' ? `/releases/${rel.id}/edit` : `/releases/${rel.id}`}
                    className="inline-flex items-center justify-center w-full min-h-[44px] rounded-control border border-navy font-semibold text-navy hover:bg-card"
                  >
                    {rel.status === 'Draft' ? 'Resume draft' : 'Open details'}
                  </Link>
                </div>
              </article>
            ))}
          </div>
        </>
      )}
    </div>
  );
}
