import { useEffect, useState } from 'react';
import { Badge, SkeletonCard, SlideDrawer } from '../components/AdminUI';
import { activityRepo } from '../data';
import type { ActivityItem } from '../data/types';

const ACTIONS: Array<'All' | ActivityItem['action']> = ['All', 'Release', 'Android', 'Content', 'Media', 'Support', 'Session'];
// Media and Session only show when something was recorded for them.
const OPTIONAL: Array<ActivityItem['action']> = ['Media', 'Session'];

export function WA15Activity() {
  const [loading, setLoading] = useState(true);
  const [items, setItems] = useState<ActivityItem[]>([]);
  const [actionFilter, setActionFilter] = useState<'All' | ActivityItem['action']>('All');
  const [search, setSearch] = useState('');
  const [selected, setSelected] = useState<ActivityItem | null>(null);

  const [failed, setFailed] = useState(false);

  useEffect(() => {
    activityRepo
      .list()
      .then(setItems)
      .catch(() => setFailed(true))
      .finally(() => setLoading(false));
  }, []);

  if (loading) return <SkeletonCard />;
  if (failed) {
    return (
      <div className="p-5 rounded-card border border-border-subtle bg-white text-meta text-secondary">
        The activity could not be loaded. Check the internet connection and open this page again.
      </div>
    );
  }
  const tabs = ACTIONS.filter((a) => a === 'All' || !OPTIONAL.includes(a) || items.some((i) => i.action === a));

  const visible = items.filter((item) => {
    if (actionFilter !== 'All' && item.action !== actionFilter) return false;
    if (!search.trim()) return true;
    const hay = `${item.title} ${item.details} ${item.at} ${item.actor}`.toLowerCase();
    return hay.includes(search.trim().toLowerCase());
  });

  return (
    <div className="space-y-5">
      <div>
        <h1 className="text-title-mobile md:text-title text-navy">Activity log</h1>
        <p className="text-meta text-secondary">Inspect releases, Android status changes, content edits, and support requests.</p>
      </div>

      <div className="flex flex-wrap items-center justify-between gap-3">
        <div className="flex flex-wrap gap-1 border-b border-border-subtle">
          {tabs.map((a) => (
            <button
              key={a}
              type="button"
              onClick={() => setActionFilter(a)}
              className={`min-h-[44px] px-3 text-meta ${
                actionFilter === a ? 'admin-tab-active' : 'text-secondary hover:text-navy font-medium'
              }`}
            >
              {a}
            </button>
          ))}
        </div>

        <input
          type="search"
          aria-label="Filter by date or text"
          value={search}
          onChange={(e) => setSearch(e.target.value)}
          placeholder="Filter date or keyword..."
          className="min-h-[44px] px-3.5 rounded-control border-[1.5px] border-border-control text-meta text-navy"
        />
      </div>

      <div className="border border-border-subtle rounded-card bg-white divide-y divide-border-subtle">
        {visible.length === 0 ? (
          <div className="p-6 text-meta text-secondary">No activity entries match this filter.</div>
        ) : (
          visible.map((ev) => (
            <button
              key={ev.id}
              type="button"
              onClick={() => setSelected(ev)}
              className="w-full text-left p-4 hover:bg-card flex flex-wrap items-center justify-between gap-3 transition-colors"
            >
              <div className="space-y-1">
                <div className="flex items-center gap-2">
                  <Badge>{ev.action}</Badge>
                  <span className="font-semibold text-navy">{ev.title}</span>
                </div>
                <p className="text-meta text-secondary">{ev.details}</p>
              </div>
              <span className="text-meta text-secondary tabular-nums">{ev.at}</span>
            </button>
          ))
        )}
      </div>

      <SlideDrawer open={Boolean(selected)} title="Activity detail" onClose={() => setSelected(null)}>
        {selected ? (
          <div className="space-y-4">
            <Badge highlight>{selected.action}</Badge>
            <h3 className="text-subsection text-navy">{selected.title}</h3>
            <dl className="space-y-2 text-meta">
              <div>
                <dt className="font-semibold text-navy">Actor</dt>
                <dd className="text-secondary">{selected.actor}</dd>
              </div>
              <div>
                <dt className="font-semibold text-navy">Time</dt>
                <dd className="text-secondary tabular-nums">{selected.at}</dd>
              </div>
              <div>
                <dt className="font-semibold text-navy">Details</dt>
                <dd className="text-secondary">{selected.details}</dd>
              </div>
            </dl>
          </div>
        ) : null}
      </SlideDrawer>
    </div>
  );
}
