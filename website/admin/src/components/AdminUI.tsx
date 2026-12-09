import React, { createContext, useCallback, useContext, useEffect, useState } from 'react';

interface ToastCtxValue {
  showToast: (msg: string) => void;
}

const ToastCtx = createContext<ToastCtxValue>({ showToast: () => {} });

export function useToast(): ToastCtxValue {
  return useContext(ToastCtx);
}

export function ToastProvider({ children }: { children: React.ReactNode }) {
  const [message, setMessage] = useState('');
  const [visible, setVisible] = useState(false);

  const showToast = useCallback((msg: string) => {
    setMessage(msg);
    setVisible(true);
  }, []);

  useEffect(() => {
    if (!visible) return;
    const t = setTimeout(() => setVisible(false), 2600);
    return () => clearTimeout(t);
  }, [visible, message]);

  return (
    <ToastCtx.Provider value={{ showToast }}>
      {children}
      <div
        className="fixed bottom-4 right-4 left-4 md:left-auto md:bottom-6 md:right-6 z-[60] flex justify-center md:justify-end pointer-events-none"
        aria-live="polite"
      >
        <div
          className={`inline-flex items-center gap-2 rounded-control bg-navy text-white px-4 py-3 text-meta font-medium transition-all duration-confirm ease-enter ${
            visible ? 'opacity-100 translate-y-0' : 'opacity-0 translate-y-2'
          }`}
        >
          <span className="ms-icon" aria-hidden="true">check_circle</span>
          <span>{message}</span>
        </div>
      </div>
    </ToastCtx.Provider>
  );
}

export function Icon({ name, size = 20, className = '' }: { name: string; size?: 20 | 24; className?: string }) {
  return (
    <span
      className={`ms-icon ${size === 24 ? 'ms-icon--24' : ''} ${className}`.trim()}
      aria-hidden="true"
    >
      {name}
    </span>
  );
}

type BtnVariant = 'primary' | 'cta' | 'secondary' | 'danger';

export function Button({
  variant = 'primary',
  busy = false,
  className = '',
  children,
  disabled,
  ...rest
}: React.ButtonHTMLAttributes<HTMLButtonElement> & {
  variant?: BtnVariant;
  busy?: boolean;
}) {
  const base =
    'admin-btn-press inline-flex items-center justify-center gap-2 min-h-[44px] px-4 py-2 rounded-control font-semibold text-body disabled:opacity-50 disabled:cursor-not-allowed';
  const styles: Record<BtnVariant, string> = {
    primary: 'bg-white border-[1.5px] border-navy text-navy hover:bg-card',
    cta: 'bg-cyan-soft border-[1.5px] border-cyan-ink text-navy hover:bg-[#d7f2f8]',
    secondary: 'bg-transparent border border-transparent text-cyan-ink hover:bg-card hover:text-navy',
    danger: 'bg-white border-[1.5px] border-navy text-navy hover:bg-card'
  };
  return (
    <button
      {...rest}
      disabled={disabled || busy}
      aria-busy={busy || undefined}
      className={`${base} ${styles[variant]} ${className}`.trim()}
    >
      {busy ? <Icon name="refresh" className="sp-spin" /> : null}
      {children}
    </button>
  );
}

export function Badge({
  children,
  highlight = false
}: {
  children: React.ReactNode;
  highlight?: boolean;
}) {
  return (
    <span
      className={`inline-flex items-center gap-1 px-2.5 py-0.5 min-h-[26px] rounded-[6px] border text-[13px] font-semibold leading-[18px] ${
        highlight ? 'bg-cyan-soft border-cyan text-navy' : 'bg-card border-border-subtle text-navy'
      }`}
    >
      {children}
    </span>
  );
}

export function Alert({
  icon = 'info',
  error = false,
  children,
  className = ''
}: {
  icon?: string;
  error?: boolean;
  children: React.ReactNode;
  className?: string;
}) {
  return (
    <div
      role={error ? 'alert' : 'status'}
      className={`flex items-start gap-2.5 p-3 rounded-card border text-navy ${
        error ? 'bg-white border-[1.5px] border-navy' : 'bg-card border-border-subtle'
      } ${className}`.trim()}
    >
      <Icon name={icon} className="mt-0.5" />
      <div className="flex-1 text-meta text-navy">{children}</div>
    </div>
  );
}

export function Stepper({
  currentStep,
  steps,
  onNavigate
}: {
  currentStep: number;
  steps: Array<{ label: string; to?: string }>;
  onNavigate?: (to: string) => void;
}) {
  return (
    <ol className="grid grid-cols-4 gap-2" aria-label="Release wizard steps">
      {steps.map((s, idx) => {
        const num = idx + 1;
        const isCurrent = num === currentStep;
        const isDone = num < currentStep;
        const canClick = Boolean(s.to && onNavigate);

        const content = (
          <>
            <span
              className={`w-6 h-6 rounded-[6px] border flex items-center justify-center text-[12px] font-bold shrink-0 ${
                isCurrent ? 'border-navy bg-white text-navy' : 'border-border-control text-navy'
              }`}
            >
              {isDone ? <Icon name="check" /> : num}
            </span>
            <span className={`${isCurrent ? 'inline' : 'hidden sm:inline'} truncate`}>{s.label}</span>
          </>
        );

        const cls = `flex items-center gap-2 px-3 py-2 min-h-[44px] rounded-control border text-[13px] font-medium transition-colors ${
          isCurrent
            ? 'bg-cyan-soft border-[1.5px] border-navy text-navy font-semibold'
            : isDone
            ? 'bg-selected border-border-subtle text-navy'
            : 'bg-white border-border-subtle text-secondary'
        }`;

        return (
          <li key={s.label}>
            {canClick ? (
              <button
                type="button"
                onClick={() => onNavigate && s.to && onNavigate(s.to)}
                className={`${cls} w-full text-left`}
                aria-current={isCurrent ? 'step' : undefined}
              >
                {content}
              </button>
            ) : (
              <div className={cls} aria-current={isCurrent ? 'step' : undefined}>
                {content}
              </div>
            )}
          </li>
        );
      })}
    </ol>
  );
}

export function SkeletonCard() {
  return (
    <div className="p-4 rounded-card border border-border-subtle bg-white space-y-3" aria-busy="true">
      <div className="h-6 w-48 rounded-control bg-card animate-pulse" />
      <div className="h-4 w-full rounded-control bg-card animate-pulse" />
      <div className="h-4 w-2/3 rounded-control bg-card animate-pulse" />
    </div>
  );
}

export function ServiceError({
  title = 'Information temporarily unavailable',
  message = 'Could not load this section right now. Try again shortly.',
  onRetry
}: {
  title?: string;
  message?: string;
  onRetry?: () => void;
}) {
  return (
    <div className="p-6 rounded-card border border-border-subtle bg-white space-y-3 sp-fade-in" role="alert">
      <Icon name="cloud_off" size={24} />
      <h2 className="text-subsection text-navy">{title}</h2>
      <p className="text-meta text-secondary">{message}</p>
      {onRetry ? (
        <div>
          <Button variant="cta" onClick={onRetry}>
            Try again
          </Button>
        </div>
      ) : null}
    </div>
  );
}

export function ModalSheet({
  open,
  title,
  onClose,
  children
}: {
  open: boolean;
  title: string;
  onClose: () => void;
  children: React.ReactNode;
}) {
  useEffect(() => {
    if (!open) return;
    const onKey = (e: KeyboardEvent) => {
      if (e.key === 'Escape') onClose();
    };
    window.addEventListener('keydown', onKey);
    return () => window.removeEventListener('keydown', onKey);
  }, [open, onClose]);

  if (!open) return null;

  return (
    <div
      className="fixed inset-0 z-50 bg-navy/40 flex items-end md:items-center justify-center p-0 md:p-4 sp-fade-in"
      onClick={(e) => {
        if (e.target === e.currentTarget) onClose();
      }}
      role="dialog"
      aria-modal="true"
      aria-label={title}
    >
      <div className="w-full md:max-w-lg bg-white border border-border-subtle rounded-t-dialog md:rounded-dialog p-5 max-h-[90vh] overflow-y-auto space-y-4">
        <div className="flex items-center justify-between gap-2">
          <h2 className="text-subsection text-navy">{title}</h2>
          <button
            type="button"
            onClick={onClose}
            aria-label="Close"
            className="min-w-[44px] min-h-[44px] inline-flex items-center justify-center rounded-control border border-border-control bg-white hover:bg-card"
          >
            <Icon name="close" />
          </button>
        </div>
        {children}
      </div>
    </div>
  );
}

export function SlideDrawer({
  open,
  title,
  onClose,
  children
}: {
  open: boolean;
  title: string;
  onClose: () => void;
  children: React.ReactNode;
}) {
  useEffect(() => {
    if (!open) return;
    const onKey = (e: KeyboardEvent) => {
      if (e.key === 'Escape') onClose();
    };
    window.addEventListener('keydown', onKey);
    return () => window.removeEventListener('keydown', onKey);
  }, [open, onClose]);

  if (!open) return null;

  return (
    <div
      className="fixed inset-0 z-50 bg-navy/40 flex justify-end sp-fade-in"
      onClick={(e) => {
        if (e.target === e.currentTarget) onClose();
      }}
      role="dialog"
      aria-modal="true"
      aria-label={title}
    >
      <div className="w-full max-w-md h-full bg-white border-l border-border-subtle p-5 overflow-y-auto space-y-4">
        <div className="flex items-center justify-between gap-2 pb-3 border-b border-border-subtle">
          <h2 className="text-subsection text-navy">{title}</h2>
          <button
            type="button"
            onClick={onClose}
            aria-label="Close drawer"
            className="min-w-[44px] min-h-[44px] inline-flex items-center justify-center rounded-control border border-border-control bg-white hover:bg-card"
          >
            <Icon name="close" />
          </button>
        </div>
        {children}
      </div>
    </div>
  );
}
