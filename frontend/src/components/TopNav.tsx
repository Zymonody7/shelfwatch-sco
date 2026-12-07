import { ExternalLink, Droplets } from 'lucide-react';
import type { TabId } from '../api/client';

interface TopNavProps {
  activeTab: TabId;
  onSelectTab: (tab: TabId) => void;
  humidityPct?: number;
  humidityRisk?: string;
}

const TABS: { id: TabId; label: string }[] = [
  { id: 'brief', label: 'Morning Brief' },
  { id: 'pick', label: 'Pick Desk' },
  { id: 'suppliers', label: 'Suppliers' },
  { id: 'humidity', label: 'Humidity & Alerts' },
];

export function TopNav({ activeTab, onSelectTab, humidityPct, humidityRisk }: TopNavProps) {
  const isDanger = (humidityPct ?? 0) >= 65 || humidityRisk === 'WARNING';
  const isWatch = !isDanger && ((humidityPct ?? 0) >= 60 || humidityRisk === 'WATCH');

  const pillClasses = isDanger
    ? 'border-[#C83219]/30 bg-[#FDF1EE] text-[#C83219]'
    : isWatch
      ? 'border-[#B86B00]/30 bg-[#FEF7E6] text-[#B86B00]'
      : 'border-[#146C43]/30 bg-[#ECF7F1] text-[#146C43]';

  return (
    <header className="sticky top-0 z-30 h-16 border-b border-[#E5E0D5] bg-[#F6F4EF]/95 backdrop-blur">
      <div className="mx-auto flex h-full max-w-[1380px] items-center justify-between px-6">
        <button
          type="button"
          onClick={() => onSelectTab('brief')}
          className="flex items-baseline gap-3 text-left focus:outline-none"
        >
          <span className="font-display text-[22px] font-semibold tracking-tight text-[#16181D]">
            ShelfWatch
          </span>
          <span className="hidden font-mono-num text-[11px] uppercase tracking-[0.08em] text-[#5C616B] lg:inline">
            CrunchCo · Harrisburg PA · Dec 11, 2026
          </span>
        </button>

        <nav className="flex h-full items-center gap-1 sm:gap-2" aria-label="Primary navigation">
          {TABS.map((t) => {
            const active = activeTab === t.id;
            return (
              <button
                key={t.id}
                type="button"
                onClick={() => onSelectTab(t.id)}
                className={`relative flex h-full items-center px-3 text-sm font-medium transition-colors ${
                  active
                    ? 'text-[#16181D] font-semibold'
                    : 'text-[#5C616B] hover:text-[#16181D]'
                }`}
              >
                {t.label}
                {active && (
                  <span className="absolute inset-x-2 bottom-0 h-[2px] bg-[#16181D]" />
                )}
              </button>
            );
          })}
        </nav>

        <div className="flex items-center gap-3">
          {humidityPct !== undefined && (
            <button
              type="button"
              onClick={() => onSelectTab('humidity')}
              className={`inline-flex items-center gap-1.5 rounded-full border px-3 py-1 font-mono-num text-xs font-medium transition hover:opacity-90 ${pillClasses}`}
              title="Inspect Harrisburg warehouse humidity telemetry"
            >
              <Droplets className="h-3.5 w-3.5" />
              <span>{humidityPct.toFixed(1)}% RH</span>
              <span className="hidden sm:inline">· {humidityRisk || 'NORMAL'}</span>
            </button>
          )}
          <a
            href="/csp/sys/%25CSP.Portal.Home.zen?$NAMESPACE=SC"
            target="_blank"
            rel="noreferrer"
            className="hidden items-center gap-1 rounded-md border border-[#E5E0D5] bg-white px-2.5 py-1.5 text-xs font-medium text-[#5C616B] transition hover:border-[#16181D]/40 hover:text-[#16181D] md:inline-flex"
            title="Open InterSystems IRIS Management Portal (SC Namespace)"
          >
            <span>SCO Portal</span>
            <ExternalLink className="h-3 w-3" />
          </a>
        </div>
      </div>
    </header>
  );
}
