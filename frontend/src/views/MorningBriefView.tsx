import { useState } from 'react';
import {
  ArrowRight,
  AlertTriangle,
  CheckCircle2,
  Droplets,
  Package,
  SlidersHorizontal,
  Truck,
  DollarSign,
  FileDown,
} from 'lucide-react';
import {
  BarChart,
  Bar,
  XAxis,
  YAxis,
  Tooltip,
  ResponsiveContainer,
  ReferenceLine,
  Cell,
  CartesianGrid,
} from 'recharts';
import {
  formatCurrency,
  formatNumber,
  resolveIssue,
  type BriefResponse,
  type TabId,
} from '../api/client';

interface MorningBriefViewProps {
  brief: BriefResponse;
  onNavigate: (tab: TabId, context?: { basketId?: string; supplierId?: string }) => void;
  onOpenKpiDrawer: () => void;
  onOpenPdfModal: () => void;
  onRefresh: () => Promise<void>;
}

const TARGET_MAP: Record<string, TabId> = {
  brief: 'brief',
  fefo: 'pick',
  suppliers: 'suppliers',
  humidity: 'humidity',
};

export function MorningBriefView({
  brief,
  onNavigate,
  onOpenKpiDrawer,
  onOpenPdfModal,
  onRefresh,
}: MorningBriefViewProps) {
  const [resolvingId, setResolvingId] = useState<string | null>(null);
  const [noteById, setNoteById] = useState<Record<string, string>>({});

  const h = brief.headline;
  const expiredPct = h.totalInventoryQty
    ? Math.round((100 * h.expiredQty) / h.totalInventoryQty)
    : 0;
  const expiringPct = h.totalInventoryQty
    ? Math.round((100 * h.expiringSoonQty) / h.totalInventoryQty)
    : 0;
  const goodPct = Math.max(0, 100 - expiredPct - expiringPct);

  const revenueData = brief.revenueByProduct.map((p) => ({
    ...p,
    shortName: p.name
      .replace(' Gift Basket', '')
      .replace(' Basket', '')
      .replace(' Kit', '')
      .replace(' Sharing Tray', '')
      .replace(' Snack Box', ''),
  }));

  const supplierData = brief.supplierRankings.map((s) => ({
    uid: s.uid,
    name: s.name,
    shortName: s.name.replace(' Confections', '').replace(' Packaging', '').replace(' Chocolatiers', ''),
    onTimeRate: s.onTimeRate,
    lateCount: s.lateCount,
    deliveredTotal: s.deliveredTotal,
    exposedOpenRevenue: s.exposedOpenRevenue,
  }));

  async function handleResolve(uid: string) {
    setResolvingId(uid);
    try {
      const note = noteById[uid]?.trim() || 'Mitigated by Sam during Monday morning brief';
      await resolveIssue(uid, note, 'manual');
      await onRefresh();
    } finally {
      setResolvingId(null);
    }
  }

  return (
    <div className="space-y-6 animate-rise">
      {/* Editorial Briefing Header */}
      <section className="flex flex-col justify-between gap-4 border-b border-[#E5E0D5] pb-5 md:flex-row md:items-end">
        <div>
          <p className="font-mono-num text-[11px] uppercase tracking-[0.08em] text-[#5C616B]">
            Monday Morning Warehouse Dispatch · Snapshot {brief.snapshotDate}
          </p>
          <h1 className="font-display mt-1 text-3xl font-semibold tracking-tight text-[#16181D] sm:text-4xl">
            Good morning, Sam.
          </h1>
          <p className="mt-1.5 max-w-2xl text-sm text-[#5C616B]">
            {h.atRiskInventoryPct}% of warehouse units need FEFO triage before holiday dispatch,{' '}
            {h.lateOpenSalesOrders} open customer orders exceed requested delivery dates, and Harrisburg
            humidity sits at{' '}
            <span className="font-mono-num font-semibold text-[#16181D]">
              {h.currentHumidityPct.toFixed(1)}% RH
            </span>
            .
          </p>
        </div>

        <div className="flex shrink-0 items-center gap-2.5">
          <button
            type="button"
            onClick={onOpenKpiDrawer}
            className="inline-flex items-center gap-2 rounded-lg border border-[#E5E0D5] bg-white px-4 py-2 text-xs font-semibold text-[#16181D] shadow-xs transition hover:border-[#16181D]"
          >
            <SlidersHorizontal className="h-3.5 w-3.5 text-[#5C616B]" />
            <span>Inspect {brief.scoKpis.length} Live SCO KPIs</span>
          </button>

          <button
            type="button"
            onClick={onOpenPdfModal}
            className="inline-flex items-center gap-2 rounded-lg bg-[#16181D] px-4 py-2 text-xs font-semibold text-white transition hover:bg-[#2C3038]"
          >
            <FileDown className="h-3.5 w-3.5" />
            <span>PDF Report</span>
          </button>
        </div>
      </section>

      {/* Row 1: 4 Hero Metric Cards */}
      <section className="grid grid-cols-1 gap-4 sm:grid-cols-2 xl:grid-cols-4">
        <button
          type="button"
          onClick={() => onNavigate('pick')}
          className="group rounded-xl border border-[#E5E0D5] bg-white p-5 text-left transition hover:border-[#16181D]/50"
        >
          <div className="flex items-center justify-between text-xs font-medium text-[#5C616B]">
            <span className="uppercase tracking-wider">At-Risk Inventory</span>
            <Package className="h-4 w-4 text-[#B86B00]" />
          </div>
          <div className="mt-3 flex items-baseline gap-2">
            <span className="font-display text-3xl font-semibold text-[#16181D]">
              {h.atRiskInventoryPct}%
            </span>
            <span className="font-mono-num text-xs text-[#5C616B]">
              {formatNumber(h.expiredQty + h.expiringSoonQty)} / {formatNumber(h.totalInventoryQty)} units
            </span>
          </div>
          <div className="mt-3 flex h-2 w-full overflow-hidden rounded-full bg-[#EFECE4]">
            <div style={{ width: `${expiredPct}%` }} className="bg-[#C83219]" title="Expired" />
            <div style={{ width: `${expiringPct}%` }} className="bg-[#D98200]" title="Expiring <= 21d" />
            <div style={{ width: `${goodPct}%` }} className="bg-[#146C43]" title="Shippable > 21d" />
          </div>
          <div className="mt-2 flex items-center justify-between font-mono-num text-[11px] text-[#5C616B]">
            <span>{formatNumber(h.shippableQty)} shippable</span>
            <span className="inline-flex items-center gap-0.5 text-[#16181D] group-hover:underline">
              Pick Desk <ArrowRight className="h-3 w-3" />
            </span>
          </div>
        </button>

        <button
          type="button"
          onClick={() => onNavigate('suppliers')}
          className="group rounded-xl border border-[#E5E0D5] bg-white p-5 text-left transition hover:border-[#16181D]/50"
        >
          <div className="flex items-center justify-between text-xs font-medium text-[#5C616B]">
            <span className="uppercase tracking-wider">Open Orders at Risk</span>
            <Truck className="h-4 w-4 text-[#C83219]" />
          </div>
          <div className="mt-3 flex items-baseline gap-2">
            <span className="font-display text-3xl font-semibold text-[#16181D]">
              {h.lateOpenSalesOrders}
            </span>
            <span className="font-mono-num text-xs text-[#5C616B]">
              of {h.openSalesOrders} open orders
            </span>
          </div>
          <p className="mt-3 font-mono-num text-xs text-[#C83219]">
            {formatCurrency(h.lateOpenOrdersValue)} committed past requested
          </p>
          <div className="mt-2 flex items-center justify-between font-mono-num text-[11px] text-[#5C616B]">
            <span>Worst: SUP-0005 (59.6%)</span>
            <span className="inline-flex items-center gap-0.5 text-[#16181D] group-hover:underline">
              Suppliers <ArrowRight className="h-3 w-3" />
            </span>
          </div>
        </button>

        <button
          type="button"
          onClick={() => onNavigate('humidity')}
          className="group rounded-xl border border-[#E5E0D5] bg-white p-5 text-left transition hover:border-[#16181D]/50"
        >
          <div className="flex items-center justify-between text-xs font-medium text-[#5C616B]">
            <span className="uppercase tracking-wider">Warehouse Humidity</span>
            <Droplets
              className={`h-4 w-4 ${
                h.currentHumidityPct >= 65
                  ? 'text-[#C83219]'
                  : h.currentHumidityPct >= 60
                    ? 'text-[#B86B00]'
                    : 'text-[#146C43]'
              }`}
            />
          </div>
          <div className="mt-3 flex items-baseline gap-2">
            <span className="font-display text-3xl font-semibold text-[#16181D]">
              {h.currentHumidityPct.toFixed(1)}%
            </span>
            <span
              className={`rounded px-1.5 py-0.5 font-mono-num text-[11px] font-semibold ${
                h.currentHumidityPct >= 65
                  ? 'bg-[#FDF1EE] text-[#C83219]'
                  : h.currentHumidityPct >= 60
                    ? 'bg-[#FEF7E6] text-[#B86B00]'
                    : 'bg-[#ECF7F1] text-[#146C43]'
              }`}
            >
              {h.humidityRiskLevel}
            </span>
          </div>
          <p className="mt-3 text-xs text-[#5C616B]">
            Harrisburg, PA · Alert threshold <span className="font-mono-num">65.0%</span>
          </p>
          <div className="mt-2 flex items-center justify-between font-mono-num text-[11px] text-[#5C616B]">
            <span>9 moisture-sensitive SKUs</span>
            <span className="inline-flex items-center gap-0.5 text-[#16181D] group-hover:underline">
              Telemetry <ArrowRight className="h-3 w-3" />
            </span>
          </div>
        </button>

        <button
          type="button"
          onClick={() => onNavigate('pick')}
          className="group rounded-xl border border-[#E5E0D5] bg-white p-5 text-left transition hover:border-[#16181D]/50"
        >
          <div className="flex items-center justify-between text-xs font-medium text-[#5C616B]">
            <span className="uppercase tracking-wider">Gift Basket Revenue</span>
            <DollarSign className="h-4 w-4 text-[#146C43]" />
          </div>
          <div className="mt-3 flex items-baseline gap-2">
            <span className="font-display text-3xl font-semibold text-[#16181D]">
              {formatCurrency(h.totalBasketRevenue)}
            </span>
          </div>
          <p className="mt-3 text-xs text-[#5C616B]">
            Top SKU: <span className="font-medium text-[#16181D]">Winter Wonderland</span>
          </p>
          <div className="mt-2 flex items-center justify-between font-mono-num text-[11px] text-[#5C616B]">
            <span>8 active gift baskets</span>
            <span className="inline-flex items-center gap-0.5 text-[#16181D] group-hover:underline">
              BOM Check <ArrowRight className="h-3 w-3" />
            </span>
          </div>
        </button>
      </section>

      {/* Row 2: Priority Actions (7 cols) + Active SCO Issues (5 cols) */}
      <section className="grid grid-cols-1 gap-6 lg:grid-cols-12">
        <div className="rounded-xl border border-[#E5E0D5] bg-white p-6 lg:col-span-7">
          <div className="flex items-center justify-between border-b border-[#E5E0D5] pb-3">
            <div>
              <h2 className="font-display text-xl font-semibold text-[#16181D]">
                Before 9:00 AM — Priority Actions
              </h2>
              <p className="text-xs text-[#5C616B]">
                Ranked by operational impact across inventory expiry, supplier delays, and humidity
              </p>
            </div>
            <span className="font-mono-num rounded bg-[#EFECE4] px-2 py-0.5 text-xs font-medium text-[#16181D]">
              {brief.priorityActions.length} items
            </span>
          </div>

          <div className="mt-4 divide-y divide-[#E5E0D5]">
            {brief.priorityActions.map((act, idx) => {
              const barColor =
                act.severity === 'critical'
                  ? 'bg-[#C83219]'
                  : act.severity === 'warning'
                    ? 'bg-[#D98200]'
                    : 'bg-[#146C43]';
              const badgeClass =
                act.severity === 'critical'
                  ? 'bg-[#FDF1EE] text-[#C83219]'
                  : act.severity === 'warning'
                    ? 'bg-[#FEF7E6] text-[#B86B00]'
                    : 'bg-[#ECF7F1] text-[#146C43]';

              return (
                <div
                  key={`${act.category}-${idx}`}
                  className="flex items-start justify-between gap-4 py-3.5 first:pt-1 last:pb-1"
                >
                  <div className="flex items-start gap-3">
                    <div className={`mt-1 h-10 w-1 shrink-0 rounded-full ${barColor}`} />
                    <div>
                      <div className="flex items-center gap-2">
                        <span
                          className={`rounded px-1.5 py-0.5 font-mono-num text-[10px] font-semibold uppercase ${badgeClass}`}
                        >
                          {act.category}
                        </span>
                        <span className="font-mono-num text-[11px] text-[#5C616B]">
                          P{act.priority}
                        </span>
                      </div>
                      <h3 className="mt-1 text-sm font-semibold text-[#16181D]">{act.title}</h3>
                      <p className="mt-0.5 text-xs leading-relaxed text-[#5C616B]">{act.detail}</p>
                    </div>
                  </div>
                  <button
                    type="button"
                    onClick={() => onNavigate(TARGET_MAP[act.targetView] ?? 'brief')}
                    className="mt-1 inline-flex shrink-0 items-center gap-1 rounded-md border border-[#E5E0D5] bg-[#F6F4EF] px-3 py-1.5 text-xs font-medium text-[#16181D] transition hover:border-[#16181D] hover:bg-white"
                  >
                    Inspect <ArrowRight className="h-3 w-3" />
                  </button>
                </div>
              );
            })}
          </div>
        </div>

        <div className="rounded-xl border border-[#E5E0D5] bg-white p-6 lg:col-span-5">
          <div className="flex items-center justify-between border-b border-[#E5E0D5] pb-3">
            <div>
              <h2 className="font-display text-xl font-semibold text-[#16181D]">
                Active SCO Issues
              </h2>
              <p className="text-xs text-[#5C616B]">Live records in SC.Data.Issue</p>
            </div>
            <span className="font-mono-num rounded bg-[#FDF1EE] px-2 py-0.5 text-xs font-semibold text-[#C83219]">
              {brief.openIssues.length} open
            </span>
          </div>

          {brief.openIssues.length === 0 ? (
            <div className="flex flex-col items-center justify-center py-10 text-center">
              <CheckCircle2 className="h-8 w-8 text-[#146C43]" />
              <p className="mt-2 text-sm font-medium text-[#16181D]">All SCO issues resolved</p>
              <p className="mt-1 text-xs text-[#5C616B]">
                Trigger a humidity storm simulation in Humidity & Alerts to test automated issue creation.
              </p>
            </div>
          ) : (
            <div className="mt-4 space-y-3">
              {brief.openIssues.map((iss) => (
                <div
                  key={iss.uid}
                  className="rounded-lg border border-[#E5E0D5] bg-[#F6F4EF]/60 p-3.5"
                >
                  <div className="flex items-center justify-between gap-2">
                    <span className="inline-flex items-center gap-1.5 font-mono-num text-[11px] font-semibold text-[#C83219]">
                      <AlertTriangle className="h-3.5 w-3.5" />
                      {iss.issueCategory}
                    </span>
                    <span className="font-mono-num text-[11px] text-[#5C616B]">
                      SEV {iss.severity} · {iss.impactedObjectId}
                    </span>
                  </div>
                  <p className="mt-1.5 text-xs leading-relaxed text-[#16181D]">
                    {iss.description}
                  </p>
                  <div className="mt-3 flex items-center gap-2">
                    <input
                      type="text"
                      value={noteById[iss.uid] ?? ''}
                      onChange={(e) =>
                        setNoteById((prev) => ({ ...prev, [iss.uid]: e.target.value }))
                      }
                      placeholder="Resolution note (optional)"
                      className="min-w-0 flex-1 rounded border border-[#E5E0D5] bg-white px-2.5 py-1 text-xs text-[#16181D] placeholder:text-[#5C616B]/70 focus:border-[#16181D] focus:outline-none"
                    />
                    <button
                      type="button"
                      disabled={resolvingId === iss.uid}
                      onClick={() => handleResolve(iss.uid)}
                      className="shrink-0 rounded bg-[#16181D] px-3 py-1 text-xs font-medium text-white transition hover:bg-[#2C3038] disabled:opacity-50"
                    >
                      {resolvingId === iss.uid ? 'Closing…' : 'Resolve in SCO'}
                    </button>
                  </div>
                </div>
              ))}
            </div>
          )}
        </div>
      </section>

      {/* Row 3: Two Side-by-Side Analytics Charts */}
      <section className="grid grid-cols-1 gap-6 lg:grid-cols-2">
        <div className="rounded-xl border border-[#E5E0D5] bg-white p-6">
          <div className="mb-4 flex items-baseline justify-between">
            <div>
              <h2 className="font-display text-xl font-semibold text-[#16181D]">
                Total Revenue by Gift Basket
              </h2>
              <p className="text-xs text-[#5C616B]">
                Backed by ShelfWatchRevenueCube · Click Pick Desk to inspect BOM limits
              </p>
            </div>
            <span className="font-mono-num text-xs font-medium text-[#146C43]">
              {formatCurrency(h.totalBasketRevenue)}
            </span>
          </div>
          <div className="h-[290px] w-full">
            <ResponsiveContainer width="100%" height="100%">
              <BarChart
                data={revenueData}
                layout="vertical"
                margin={{ top: 4, right: 24, left: 10, bottom: 4 }}
              >
                <CartesianGrid strokeDasharray="3 3" horizontal={false} stroke="#EFECE4" />
                <XAxis
                  type="number"
                  tickFormatter={(v) => `$${Math.round(v / 1000)}k`}
                  tick={{ fontSize: 11, fill: '#5C616B', fontFamily: 'JetBrains Mono' }}
                  axisLine={{ stroke: '#E5E0D5' }}
                  tickLine={false}
                />
                <YAxis
                  type="category"
                  dataKey="shortName"
                  width={182}
                  tick={{ fontSize: 11, fill: '#16181D', fontFamily: 'Plus Jakarta Sans' }}
                  axisLine={false}
                  tickLine={false}
                />
                <Tooltip
                  cursor={{ fill: '#F6F4EF' }}
                  contentStyle={{
                    backgroundColor: '#FFFFFF',
                    borderColor: '#E5E0D5',
                    borderRadius: 8,
                    fontSize: 12,
                  }}
                  formatter={(value: number) => [formatCurrency(value), 'Revenue']}
                />
                <Bar dataKey="revenue" radius={[0, 4, 4, 0]} barSize={18}>
                  {revenueData.map((entry, idx) => (
                    <Cell
                      key={entry.uid}
                      fill={idx === 0 ? '#16181D' : idx < 3 ? '#3A404D' : '#7C828D'}
                    />
                  ))}
                </Bar>
              </BarChart>
            </ResponsiveContainer>
          </div>
        </div>

        <div className="rounded-xl border border-[#E5E0D5] bg-white p-6">
          <div className="mb-4 flex items-baseline justify-between">
            <div>
              <h2 className="font-display text-xl font-semibold text-[#16181D]">
                Supplier On-Time Delivery (%)
              </h2>
              <p className="text-xs text-[#5C616B]">
                Backed by SupplyShipmentCube · Dashed line marks 85% SLA target
              </p>
            </div>
            <span className="font-mono-num text-xs font-medium text-[#C83219]">
              2 below SLA
            </span>
          </div>
          <div className="h-[290px] w-full">
            <ResponsiveContainer width="100%" height="100%">
              <BarChart
                data={supplierData}
                layout="vertical"
                margin={{ top: 18, right: 24, left: 10, bottom: 4 }}
              >
                <CartesianGrid strokeDasharray="3 3" horizontal={false} stroke="#EFECE4" />
                <XAxis
                  type="number"
                  domain={[0, 100]}
                  tickFormatter={(v) => `${v}%`}
                  tick={{ fontSize: 11, fill: '#5C616B', fontFamily: 'JetBrains Mono' }}
                  axisLine={{ stroke: '#E5E0D5' }}
                  tickLine={false}
                />
                <YAxis
                  type="category"
                  dataKey="shortName"
                  width={132}
                  tick={{ fontSize: 11, fill: '#16181D', fontFamily: 'Plus Jakarta Sans' }}
                  axisLine={false}
                  tickLine={false}
                />
                <Tooltip
                  cursor={{ fill: '#F6F4EF' }}
                  contentStyle={{
                    backgroundColor: '#FFFFFF',
                    borderColor: '#E5E0D5',
                    borderRadius: 8,
                    fontSize: 12,
                  }}
                  formatter={(value: number) => [`${value}%`, 'On-Time Rate']}
                />
                <ReferenceLine
                  x={85}
                  stroke="#5C616B"
                  strokeDasharray="4 4"
                  label={{
                    value: '85% SLA',
                    position: 'top',
                    fill: '#5C616B',
                    fontSize: 10,
                    fontFamily: 'JetBrains Mono',
                  }}
                />
                <Bar dataKey="onTimeRate" radius={[0, 4, 4, 0]} barSize={20}>
                  {supplierData.map((entry) => (
                    <Cell
                      key={entry.uid}
                      fill={
                        entry.onTimeRate < 70
                          ? '#C83219'
                          : entry.onTimeRate < 90
                            ? '#D98200'
                            : '#146C43'
                      }
                    />
                  ))}
                </Bar>
              </BarChart>
            </ResponsiveContainer>
          </div>
        </div>
      </section>
    </div>
  );
}
