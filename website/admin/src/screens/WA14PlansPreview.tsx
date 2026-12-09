import { useEffect, useState } from 'react';
import { Alert, Badge, SkeletonCard } from '../components/AdminUI';
import { mockPlansRepo } from '../data/mock';
import type { BillingPeriod, PlanConfig } from '../data/types';
import { formatPkr } from '../lib/format';

export function WA14PlansPreview() {
  const [loading, setLoading] = useState(true);
  const [plans, setPlans] = useState<PlanConfig | null>(null);
  const [period, setPeriod] = useState<BillingPeriod>('monthly');

  useEffect(() => {
    mockPlansRepo.getConfig().then((cfg) => {
      setPlans(cfg);
      setLoading(false);
    });
  }, []);

  if (loading || !plans) return <SkeletonCard />;

  return (
    <div className="space-y-6">
      <div className="flex flex-wrap items-center justify-between gap-3">
        <div>
          <h1 className="text-title-mobile md:text-title text-navy">Plans preview</h1>
          <p className="text-meta text-secondary">Read-only mirror of what showroom owners see on the Plans page.</p>
        </div>

        <div className="flex gap-1 border-b border-border-subtle" role="tablist" aria-label="Billing period">
          {(
            [
              { id: 'monthly', label: 'Monthly' },
              { id: '6months', label: '6 Months' },
              { id: 'yearly', label: 'Yearly' }
            ] as const
          ).map((p) => (
            <button
              key={p.id}
              type="button"
              role="tab"
              aria-selected={period === p.id}
              onClick={() => setPeriod(p.id)}
              className={`min-h-[44px] px-4 text-meta ${
                period === p.id ? 'admin-tab-active' : 'text-secondary hover:text-navy font-medium'
              }`}
            >
              {p.label}
            </button>
          ))}
        </div>
      </div>

      <Alert icon="info">
        <strong>Read-only preview:</strong> Edit these prices, trial days, and Lifetime discount settings in the desktop <strong>License Manager</strong> tool.
      </Alert>

      <div className="grid grid-cols-1 md:grid-cols-3 gap-4 tabular-nums">
        {plans.tiers.map((tier) => (
          <article
            key={tier.id}
            className={`p-5 rounded-card bg-white space-y-3 ${
              tier.popular ? 'border-2 border-navy' : 'border border-border-subtle'
            }`}
          >
            <div className="flex items-center justify-between">
              <h2 className="text-subsection text-navy">{tier.name}</h2>
              {tier.popular ? <Badge highlight>Popular</Badge> : null}
            </div>
            <div className="text-title text-navy">{formatPkr(tier.prices[period])}</div>
            <ul className="space-y-1.5 text-meta text-secondary">
              <li>{tier.phones}</li>
              <li>{tier.branches}</li>
              <li>{tier.staff}</li>
              <li>{tier.support}</li>
            </ul>
          </article>
        ))}
      </div>

      <div className="grid grid-cols-1 md:grid-cols-2 gap-4">
        <div className="p-5 rounded-card border border-border-subtle bg-card space-y-1.5 tabular-nums">
          <h2 className="text-subsection text-navy">Windows Lifetime &amp; Trial</h2>
          <p className="text-meta text-secondary">Lifetime: <strong>{formatPkr(plans.lifetimePricePkr)}</strong> one-time offline</p>
          <p className="text-meta text-secondary">Free trial: <strong>{plans.trialDays} days</strong> · Lifetime-to-Cloud discount: <strong>{plans.lifetimeDiscountPct}%</strong></p>
          <p className="text-meta text-secondary">WhatsApp contact: <strong>{plans.whatsapp}</strong></p>
        </div>

        <div className="p-5 rounded-card border border-border-subtle bg-card space-y-1.5">
          <h2 className="text-subsection text-navy">License Extensions</h2>
          {plans.extensions.map((ext) => (
            <div key={ext.duration} className="flex justify-between text-meta text-secondary">
              <span>{ext.duration}</span>
              <span className="font-semibold text-navy">{ext.priceLabel}</span>
            </div>
          ))}
        </div>
      </div>
    </div>
  );
}
