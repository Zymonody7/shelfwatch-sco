import { useEffect, useState } from 'react';
import { ArrowRight, MapPin, AlertCircle, CheckCircle2 } from 'lucide-react';
import { formatCurrency, formatNumber, getSuppliers, type SupplierItem } from '../api/client';

interface SuppliersViewProps {
  onOpenBasket: (basketId: string) => void;
}

export function SuppliersView({ onOpenBasket }: SuppliersViewProps) {
  const [suppliers, setSuppliers] = useState<SupplierItem[]>([]);
  const [selectedUid, setSelectedUid] = useState<string>('SUP-0005');
  const [loading, setLoading] = useState(true);

  useEffect(() => {
    getSuppliers()
      .then((res) => {
        setSuppliers(res.suppliers);
        if (res.suppliers.length > 0 && !res.suppliers.some((s) => s.uid === selectedUid)) {
          setSelectedUid(res.suppliers[0].uid);
        }
      })
      .finally(() => setLoading(false));
  }, []);

  const selected = suppliers.find((s) => s.uid === selectedUid) ?? suppliers[0];

  return (
    <div className="space-y-6 animate-rise">
      <div className="border-b border-[#E5E0D5] pb-4">
        <p className="font-mono-num text-[11px] uppercase tracking-[0.08em] text-[#5C616B]">
          Task 1 · Supplier Performance KPI &amp; Downstream Basket Impact
        </p>
        <h1 className="font-display mt-0.5 text-3xl font-semibold text-[#16181D]">
          Supplier Scorecard
        </h1>
        <p className="mt-1 text-sm text-[#5C616B]">
          On-time delivery calculated across 1,667 delivered supply shipments in SCO (SupplyShipmentCube).
          Click a supplier to inspect delayed in-transit loads and exposed holiday gift baskets.
        </p>
      </div>

      {/* Scorecard Table */}
      <div className="overflow-x-auto rounded-xl border border-[#E5E0D5] bg-white">
        <table className="w-full text-left text-xs">
          <thead className="border-b border-[#E5E0D5] bg-[#EFECE4] font-mono-num text-[10px] uppercase tracking-wider text-[#5C616B]">
            <tr>
              <th className="px-4 py-3">Supplier</th>
              <th className="px-4 py-3">Tier</th>
              <th className="px-4 py-3">On-Time Rate</th>
              <th className="px-4 py-3 text-right">Delivered (On / Late)</th>
              <th className="px-4 py-3 text-right">Avg Late</th>
              <th className="px-4 py-3 text-right">In Transit (Delayed)</th>
              <th className="px-4 py-3 text-right">Open PO Spend</th>
            </tr>
          </thead>
          <tbody className="divide-y divide-[#E5E0D5]">
            {loading ? (
              <tr>
                <td colSpan={7} className="px-4 py-8 text-center text-[#5C616B]">
                  Loading supplier telemetry…
                </td>
              </tr>
            ) : (
              suppliers.map((s) => {
                const isSelected = selected?.uid === s.uid;
                const isCritical = s.onTimeRate < 70;
                const isWarn = !isCritical && s.onTimeRate < 90;
                const barColor = isCritical
                  ? 'bg-[#C83219]'
                  : isWarn
                    ? 'bg-[#D98200]'
                    : 'bg-[#146C43]';
                const rateText = isCritical
                  ? 'text-[#C83219]'
                  : isWarn
                    ? 'text-[#B86B00]'
                    : 'text-[#146C43]';

                return (
                  <tr
                    key={s.uid}
                    onClick={() => setSelectedUid(s.uid)}
                    className={`cursor-pointer transition ${
                      isSelected ? 'bg-[#F6F4EF]' : 'hover:bg-[#F6F4EF]/60'
                    }`}
                  >
                    <td className="px-4 py-3.5">
                      <div className="font-semibold text-[#16181D]">{s.name}</div>
                      <div className="font-mono-num text-[11px] text-[#5C616B]">{s.uid}</div>
                    </td>
                    <td className="px-4 py-3.5">
                      <span className="rounded bg-[#EFECE4] px-2 py-0.5 font-mono-num text-[11px] capitalize text-[#16181D]">
                        {s.tier}
                      </span>
                    </td>
                    <td className="px-4 py-3.5">
                      <div className="flex items-center gap-3">
                        <span className={`w-12 font-mono-num text-sm font-bold ${rateText}`}>
                          {s.onTimeRate.toFixed(1)}%
                        </span>
                        <div className="h-2 w-28 overflow-hidden rounded-full bg-[#EFECE4]">
                          <div
                            className={`h-full rounded-full ${barColor}`}
                            style={{ width: `${s.onTimeRate}%` }}
                          />
                        </div>
                      </div>
                    </td>
                    <td className="px-4 py-3.5 text-right font-mono-num">
                      <span className="text-[#16181D]">{formatNumber(s.onTimeCount)}</span>
                      <span className="text-[#5C616B]"> / </span>
                      <span className={s.lateCount > 50 ? 'font-semibold text-[#C83219]' : 'text-[#5C616B]'}>
                        {formatNumber(s.lateCount)}
                      </span>
                    </td>
                    <td className="px-4 py-3.5 text-right font-mono-num text-[#16181D]">
                      {s.avgDaysLate > 0 ? `+${s.avgDaysLate}d` : '0d'}
                    </td>
                    <td className="px-4 py-3.5 text-right font-mono-num">
                      <span>{s.inTransitCount}</span>{' '}
                      {s.delayedInTransitCount > 0 && (
                        <span className="rounded bg-[#FDF1EE] px-1.5 py-0.5 text-[10px] font-semibold text-[#C83219]">
                          {s.delayedInTransitCount} late
                        </span>
                      )}
                    </td>
                    <td className="px-4 py-3.5 text-right font-mono-num font-semibold text-[#16181D]">
                      {formatCurrency(s.exposedOpenRevenue)}
                    </td>
                  </tr>
                );
              })
            )}
          </tbody>
        </table>
      </div>

      {/* Selected Supplier Drilldown */}
      {selected && (
        <div className="grid grid-cols-1 gap-6 lg:grid-cols-12">
          <div className="rounded-xl border border-[#E5E0D5] bg-white p-6 lg:col-span-5">
            <div className="flex items-start justify-between border-b border-[#E5E0D5] pb-3">
              <div>
                <span className="font-mono-num text-xs text-[#5C616B]">{selected.uid}</span>
                <h2 className="font-display text-2xl font-semibold text-[#16181D]">
                  {selected.name}
                </h2>
              </div>
              <span
                className={`rounded-full px-3 py-1 font-mono-num text-xs font-semibold ${
                  selected.onTimeRate < 70
                    ? 'bg-[#FDF1EE] text-[#C83219]'
                    : 'bg-[#ECF7F1] text-[#146C43]'
                }`}
              >
                {selected.onTimeRate.toFixed(1)}% OTD
              </span>
            </div>

            <div className="mt-4">
              <h3 className="font-mono-num text-[11px] uppercase tracking-wider text-[#5C616B]">
                Supplied Components ({selected.suppliedParts.length})
              </h3>
              <div className="mt-2 flex flex-wrap gap-2">
                {selected.suppliedParts.map((p) => (
                  <span
                    key={p.uid}
                    className="rounded-md border border-[#E5E0D5] bg-[#F6F4EF] px-2.5 py-1 text-xs text-[#16181D]"
                  >
                    <strong className="font-mono-num">{p.uid}</strong> · {p.name}
                  </span>
                ))}
              </div>
            </div>

            <div className="mt-5">
              <h3 className="font-mono-num text-[11px] uppercase tracking-wider text-[#5C616B]">
                Impacted Gift Baskets ({selected.impactedBaskets.length})
              </h3>
              <p className="mt-0.5 text-xs text-[#5C616B]">
                Click any basket to inspect its BOM &amp; FEFO readiness on Pick Desk
              </p>
              <div className="mt-2.5 space-y-2">
                {selected.impactedBaskets.map((b) => (
                  <button
                    key={b.uid}
                    type="button"
                    onClick={() => onOpenBasket(b.uid)}
                    className="flex w-full items-center justify-between rounded-lg border border-[#E5E0D5] bg-[#F6F4EF]/60 px-3 py-2 text-left text-xs transition hover:border-[#16181D] hover:bg-white"
                  >
                    <span>
                      <strong className="font-mono-num text-[#16181D]">{b.uid}</strong>{' '}
                      <span className="text-[#5C616B]">· {b.name}</span>
                    </span>
                    <ArrowRight className="h-3.5 w-3.5 text-[#16181D]" />
                  </button>
                ))}
              </div>
            </div>
          </div>

          <div className="rounded-xl border border-[#E5E0D5] bg-white p-6 lg:col-span-7">
            <h3 className="font-display text-xl font-semibold text-[#16181D]">
              In-Transit Shipments ({selected.inTransitCount} active)
            </h3>
            <p className="mt-0.5 text-xs text-[#5C616B]">
              Sorted by delay risk — comparing carrier ETA against requested delivery date
            </p>

            <div className="mt-4 overflow-x-auto rounded-lg border border-[#E5E0D5]">
              <table className="w-full text-left text-xs">
                <thead className="bg-[#EFECE4] font-mono-num text-[10px] uppercase text-[#5C616B]">
                  <tr>
                    <th className="px-3 py-2.5">Shipment</th>
                    <th className="px-3 py-2.5">Requested</th>
                    <th className="px-3 py-2.5">ETA</th>
                    <th className="px-3 py-2.5">Status</th>
                    <th className="px-3 py-2.5">Coordinates</th>
                  </tr>
                </thead>
                <tbody className="divide-y divide-[#E5E0D5]">
                  {selected.inTransitShipments.map((sh) => (
                    <tr key={sh.uid}>
                      <td className="px-3 py-2.5 font-mono-num font-medium text-[#16181D]">
                        {sh.uid.slice(0, 8)}…
                        <div className="text-[10px] text-[#5C616B]">
                          {sh.carrierId} · {sh.transportMode}
                        </div>
                      </td>
                      <td className="px-3 py-2.5 font-mono-num text-[#5C616B]">
                        {sh.requestedDate}
                      </td>
                      <td className="px-3 py-2.5 font-mono-num font-semibold text-[#16181D]">
                        {sh.eta}
                      </td>
                      <td className="px-3 py-2.5">
                        {sh.delayed ? (
                          <span className="inline-flex items-center gap-1 rounded bg-[#FDF1EE] px-2 py-0.5 font-mono-num text-[10px] font-semibold text-[#C83219]">
                            <AlertCircle className="h-3 w-3" /> +{sh.delayDays}d LATE
                          </span>
                        ) : (
                          <span className="inline-flex items-center gap-1 rounded bg-[#ECF7F1] px-2 py-0.5 font-mono-num text-[10px] font-semibold text-[#146C43]">
                            <CheckCircle2 className="h-3 w-3" /> ON SCHEDULE
                          </span>
                        )}
                      </td>
                      <td className="px-3 py-2.5 font-mono-num text-[11px] text-[#5C616B]">
                        <span className="inline-flex items-center gap-1">
                          <MapPin className="h-3 w-3" />
                          {sh.latestCoordinate || '—'}
                        </span>
                      </td>
                    </tr>
                  ))}
                </tbody>
              </table>
            </div>
          </div>
        </div>
      )}
    </div>
  );
}
