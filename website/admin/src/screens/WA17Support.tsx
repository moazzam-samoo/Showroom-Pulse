import { useEffect, useState } from 'react';
import { Badge, Button, Icon, SkeletonCard, useToast } from '../components/AdminUI';
import { supportRepo } from '../data';
import type { SupportStatus, SupportTicket } from '../data/types';
import { buildWhatsAppUrl } from '../lib/format';

const FILTERS: Array<'All' | SupportStatus> = ['All', 'New', 'Open', 'Closed'];

export function WA17Support() {
  const { showToast } = useToast();
  const [loading, setLoading] = useState(true);
  const [tickets, setTickets] = useState<SupportTicket[]>([]);
  const [filter, setFilter] = useState<'All' | SupportStatus>('All');
  const [selectedId, setSelectedId] = useState('');

  const [failed, setFailed] = useState('');

  useEffect(() => {
    supportRepo
      .list()
      .then((list) => {
        setTickets(list);
        if (list[0]) setSelectedId(list[0].id);
      })
      .catch((e) => setFailed(e instanceof Error ? e.message : 'unknown error'))
      .finally(() => setLoading(false));
  }, []);

  async function setStatus(ticket: SupportTicket, status: SupportStatus) {
    try {
      const updated = await supportRepo.updateStatus(ticket.id, status);
      setTickets((prev) => prev.map((t) => (t.id === updated.id ? updated : t)));
      showToast(`Marked as ${status}`);
    } catch (e) {
      showToast(e instanceof Error ? e.message : 'Could not change the status.');
    }
  }

  if (loading) return <SkeletonCard />;
  if (failed) {
    return (
      <div className="p-5 rounded-card border border-border-subtle bg-white text-meta text-secondary">
        The requests could not be loaded ({failed}). Sign out and in again, then open this page again.
      </div>
    );
  }

  const filtered = filter === 'All' ? tickets : tickets.filter((t) => t.status === filter);
  const selected = filtered.find((t) => t.id === selectedId) || filtered[0] || null;

  return (
    <div className="space-y-5">
      <div>
        <h1 className="text-title-mobile md:text-title text-navy">Support inbox</h1>
        <p className="text-meta text-secondary">
          Everything sent from the public Contact page: questions, and trial, extension and Lifetime requests with a PC ID.
          A license is approved in the License Manager on the developer PC; here you reply and close.
        </p>
      </div>

      <div className="flex flex-wrap gap-2 border-b border-border-subtle">
        {FILTERS.map((f) => (
          <button
            key={f}
            type="button"
            onClick={() => setFilter(f)}
            className={`min-h-[44px] px-4 text-meta ${
              filter === f ? 'admin-tab-active' : 'text-secondary hover:text-navy font-medium'
            }`}
          >
            {f}
          </button>
        ))}
      </div>

      <div className="grid grid-cols-1 lg:grid-cols-12 gap-5 items-start">
        <div className="lg:col-span-5 space-y-2">
          {filtered.length === 0 ? (
            <div className="p-5 rounded-card border border-border-subtle bg-white text-meta text-secondary">
              No requests under {filter}.
            </div>
          ) : (
            filtered.map((t) => (
              <button
                key={t.id}
                type="button"
                onClick={() => setSelectedId(t.id)}
                className={`w-full text-left p-4 rounded-card border transition-colors ${
                  selected?.id === t.id
                    ? 'bg-cyan-soft border-[1.5px] border-navy'
                    : 'bg-white border-border-subtle hover:bg-card'
                }`}
              >
                <div className="flex items-center justify-between gap-2">
                  <span className="font-semibold text-navy">{t.showroom}</span>
                  <Badge highlight={t.status === 'New'}>{t.status}</Badge>
                </div>
                <div className="text-meta text-secondary mt-1">{t.topic} · {t.name}</div>
                {t.source === 'license' ? (
                  <div className="mt-1">
                    <Badge>License request</Badge>
                  </div>
                ) : null}
                <div className="text-[12px] text-secondary mt-1 tabular-nums">{t.createdAt}</div>
              </button>
            ))
          )}
        </div>

        <div className="lg:col-span-7">
          {selected ? (
            <article className="p-5 rounded-card border border-border-subtle bg-white space-y-4">
              <div className="flex flex-wrap items-center justify-between gap-2">
                <div>
                  <h2 className="text-section text-navy">{selected.showroom}</h2>
                  <p className="text-meta text-secondary">{selected.topic}</p>
                </div>
                <Badge highlight={selected.status === 'New'}>{selected.status}</Badge>
              </div>

              <dl className="grid grid-cols-1 sm:grid-cols-2 gap-3 text-meta pt-2 border-t border-border-subtle">
                <div>
                  <dt className="font-semibold text-navy">Name</dt>
                  <dd className="text-secondary">{selected.name}</dd>
                </div>
                <div>
                  <dt className="font-semibold text-navy">WhatsApp</dt>
                  <dd className="text-secondary tabular-nums">{selected.whatsapp}</dd>
                </div>
                {selected.pcId ? (
                  <div className="sm:col-span-2">
                    <dt className="font-semibold text-navy">PC ID</dt>
                    <dd className="text-secondary tabular-nums break-all">{selected.pcId}</dd>
                  </div>
                ) : null}
                {selected.message ? (
                  <div className="sm:col-span-2">
                    <dt className="font-semibold text-navy">{selected.source === 'license' ? 'Details' : 'Message'}</dt>
                    <dd className="text-secondary">{selected.message}</dd>
                  </div>
                ) : null}
              </dl>

              {selected.source === 'license' ? (
                <p className="p-3 rounded-control bg-card text-meta text-secondary">
                  To give this PC its license, open the License Manager on your PC and create or renew the license for this PC ID.
                  The app opens by itself on its next check.
                </p>
              ) : null}

              <div className="flex flex-wrap gap-2 pt-2 border-t border-border-subtle">
                <a
                  href={buildWhatsAppUrl(
                    `Assalam-o-Alaikum ${selected.name} (${selected.showroom}), regarding your Showroom Pulse request (${selected.topic}):`,
                    selected.whatsapp
                  )}
                  target="_blank"
                  rel="noopener noreferrer"
                  className="inline-flex items-center gap-2 min-h-[44px] px-4 rounded-control border-[1.5px] border-cyan-ink bg-cyan-soft font-semibold text-navy no-underline hover:bg-[#d7f2f8]"
                >
                  <Icon name="chat" />
                  <span>Reply on WhatsApp</span>
                </a>
                {selected.status !== 'Closed' ? (
                  <Button type="button" onClick={() => setStatus(selected, 'Closed')}>
                    Mark closed
                  </Button>
                ) : (
                  <Button type="button" onClick={() => setStatus(selected, 'Open')}>
                    Reopen
                  </Button>
                )}
              </div>
            </article>
          ) : null}
        </div>
      </div>
    </div>
  );
}
