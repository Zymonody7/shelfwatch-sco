import { useEffect, useState } from 'react';
import {
  Search,
  PackageCheck,
  AlertOctagon,
  ChevronDown,
  ChevronRight,
  Copy,
  Check,
  Droplets,
} from 'lucide-react';
import {
  formatCurrency,
  formatNumber,
  getBasketPlan,
  getCatalog,
  getNextLot,
  type BasketPlanResponse,
  type CatalogResponse,
  type NextLotResponse,
} from '../api/client';

interface PickDeskViewProps {
  initialBasketId?: string;
}

export function PickDeskView({ initialBasketId }: PickDeskViewProps) {
  const [mode, setMode] = useState<'component' | 'basket'>(
    initialBasketId ? 'basket' : 'component',
  );
  const [minDays, setMinDays] = useState<number>(21);
  const [query, setQuery] = useState('');
  const [catalog, setCatalog] = useState<CatalogResponse | null>(null);
  const [selectedPartId, setSelectedPartId] = useState<string>('PART004');
  const [selectedBasketId, setSelectedBasketId] = useState<string>(initialBasketId || 'PROD004');
  const [lotDetail, setLotDetail] = useState<NextLotResponse | null>(null);
  const [basketPlan, setBasketPlan] = useState<BasketPlanResponse | null>(null);
  const [loadingDetail, setLoadingDetail] = useState(false);
  const [apiOpen, setApiOpen] = useState(false);
  const [copied, setCopied] = useState(false);

  useEffect(() => {
    if (initialBasketId) {
      setMode('basket');
      setSelectedBasketId(initialBasketId);
    }
  }, [initialBasketId]);

  useEffect(() => {
    getCatalog('2026-12-11', minDays).then(setCatalog).catch(console.error);
  }, [minDays]);

  useEffect(() => {
    if (mode !== 'component' || !selectedPartId) return;
    setLoadingDetail(true);
    getNextLot(selectedPartId, '2026-12-11', minDays)
      .then(setLotDetail)
      .finally(() => setLoadingDetail(false));
  }, [mode, selectedPartId, minDays]);

  useEffect(() => {
    if (mode !== 'basket' || !selectedBasketId) return;
    setLoadingDetail(true);
    getBasketPlan(selectedBasketId, '2026-12-11', minDays)
      .then(setBasketPlan)
      .finally(() => setLoadingDetail(false));
  }, [mode, selectedBasketId, minDays]);

  const q = query.trim().toLowerCase();
  const filteredParts = (catalog?.parts ?? []).filter(
    (p) =>
      p.uid.toLowerCase().includes(q) ||
      p.name.toLowerCase().includes(q) ||
      p.category.toLowerCase().includes(q),
  );
  const filteredBaskets = (catalog?.baskets ?? []).filter(
    (b) => b.uid.toLowerCase().includes(q) || b.name.toLowerCase().includes(q),
  );

  const apiEndpoint =
    mode === 'component'
      ? `/api/shelfwatch/v1/lots/next/${selectedPartId}?asOf=2026-12-11&minDays=${minDays}`
      : `/api/shelfwatch/v1/lots/basket/${selectedBasketId}?asOf=2026-12-11&minDays=${minDays}`;

  function handleCopyCurl() {
    const cmd = `curl -s "http://localhost:52773${apiEndpoint}"`;
    navigator.clipboard?.writeText(cmd);
    setCopied(true);
    setTimeout(() => setCopied(false), 1500);
  }

  return (
    <div className="space-y-5 animate-rise">
      {/* Top Toolbar */}
      <div className="flex flex-col justify-between gap-4 border-b border-[#E5E0D5] pb-4 md:flex-row md:items-center">
        <div>
          <p className="font-mono-num text-[11px] uppercase tracking-[0.08em] text-[#5C616B]">
            Task 2 · Next-Expiring Lot FEFO &amp; Gift Basket BOM Readiness
          </p>
          <h1 className="font-display mt-0.5 text-3xl font-semibold text-[#16181D]">
            FEFO Pick Desk
          </h1>
        </div>

        <div className="flex flex-wrap items-center gap-3">
          <div className="inline-flex rounded-lg border border-[#E5E0D5] bg-[#EFECE4] p-1">
            <button
              type="button"
              onClick={() => setMode('component')}
              className={`rounded-md px-3.5 py-1.5 text-xs font-semibold transition ${
                mode === 'component'
                  ? 'bg-white text-[#16181D] shadow-xs'
                  : 'text-[#5C616B] hover:text-[#16181D]'
              }`}
            >
              Component FEFO
            </button>
            <button
              type="button"
              onClick={() => setMode('basket')}
              className={`rounded-md px-3.5 py-1.5 text-xs font-semibold transition ${
                mode === 'basket'
                  ? 'bg-white text-[#16181D] shadow-xs'
                  : 'text-[#5C616B] hover:text-[#16181D]'
              }`}
            >
              Gift Basket BOM
            </button>
          </div>

          <div className="inline-flex items-center gap-1 rounded-lg border border-[#E5E0D5] bg-white px-2.5 py-1">
            <span className="mr-1 font-mono-num text-[11px] text-[#5C616B]">Buffer:</span>
            {[14, 21, 30].map((d) => (
              <button
                key={d}
                type="button"
                onClick={() => setMinDays(d)}
                className={`rounded px-2 py-0.5 font-mono-num text-xs font-medium transition ${
                  minDays === d
                    ? 'bg-[#16181D] text-white'
                    : 'text-[#5C616B] hover:bg-[#EFECE4] hover:text-[#16181D]'
                }`}
              >
                {d}d
              </button>
            ))}
          </div>
        </div>
      </div>

      {/* 12-Col Master-Detail Workspace */}
      <div className="grid grid-cols-1 gap-6 lg:grid-cols-12">
        {/* Left Catalog List */}
        <aside className="rounded-xl border border-[#E5E0D5] bg-white p-4 lg:col-span-4">
          <div className="relative">
            <Search className="pointer-events-none absolute left-3 top-2.5 h-4 w-4 text-[#5C616B]" />
            <input
              type="text"
              value={query}
              onChange={(e) => setQuery(e.target.value)}
              placeholder={mode === 'component' ? 'Search 16 parts...' : 'Search 8 gift baskets...'}
              className="w-full rounded-lg border border-[#E5E0D5] bg-[#F6F4EF] py-2 pl-9 pr-3 text-xs text-[#16181D] placeholder:text-[#5C616B] focus:border-[#16181D] focus:bg-white focus:outline-none"
            />
          </div>

          <div className="mt-3 max-h-[620px] space-y-1.5 overflow-y-auto pr-1">
            {mode === 'component'
              ? filteredParts.map((p) => {
                  const active = p.uid === selectedPartId;
                  return (
                    <button
                      key={p.uid}
                      type="button"
                      onClick={() => setSelectedPartId(p.uid)}
                      className={`w-full rounded-lg border p-3 text-left transition ${
                        active
                          ? 'border-[#16181D] bg-[#F6F4EF]'
                          : 'border-transparent hover:border-[#E5E0D5] hover:bg-[#F6F4EF]/50'
                      }`}
                    >
                      <div className="flex items-center justify-between gap-2">
                        <span className="font-mono-num text-xs font-semibold text-[#16181D]">
                          {p.uid}
                        </span>
                        <span
                          className={`font-mono-num text-[11px] font-medium ${
                            p.summary.shippableQty < 400 ? 'text-[#C83219]' : 'text-[#146C43]'
                          }`}
                        >
                          {formatNumber(p.summary.shippableQty)} shippable
                        </span>
                      </div>
                      <p className="mt-0.5 text-xs font-medium text-[#16181D]">{p.name}</p>
                      <div className="mt-1 flex items-center justify-between font-mono-num text-[10px] text-[#5C616B]">
                        <span>{p.category}</span>
                        <span>
                          {p.skippedCount > 0 ? `${p.skippedCount} lots skipped` : 'All lots valid'}
                        </span>
                      </div>
                    </button>
                  );
                })
              : filteredBaskets.map((b) => {
                  const active = b.uid === selectedBasketId;
                  return (
                    <button
                      key={b.uid}
                      type="button"
                      onClick={() => setSelectedBasketId(b.uid)}
                      className={`w-full rounded-lg border p-3 text-left transition ${
                        active
                          ? 'border-[#16181D] bg-[#F6F4EF]'
                          : 'border-transparent hover:border-[#E5E0D5] hover:bg-[#F6F4EF]/50'
                      }`}
                    >
                      <div className="flex items-center justify-between gap-2">
                        <span className="font-mono-num text-xs font-semibold text-[#16181D]">
                          {b.uid}
                        </span>
                        <span
                          className={`rounded px-1.5 py-0.5 font-mono-num text-[10px] font-semibold ${
                            b.maxPackableBaskets < 150
                              ? 'bg-[#FDF1EE] text-[#C83219]'
                              : 'bg-[#ECF7F1] text-[#146C43]'
                          }`}
                        >
                          {b.maxPackableBaskets} packable
                        </span>
                      </div>
                      <p className="mt-0.5 text-xs font-medium text-[#16181D]">{b.name}</p>
                      <p className="mt-1 font-mono-num text-[10px] text-[#5C616B]">
                        Bottleneck: {b.bottleneck?.itemId} ({b.bottleneck?.shippableQty} qty)
                      </p>
                    </button>
                  );
                })}
          </div>
        </aside>

        {/* Right Detail Panel */}
        <section className="space-y-5 lg:col-span-8">
          {mode === 'component' && lotDetail && (
            <>
              {/* Packing-Slip Pick Ticket */}
              <div className="rounded-xl border border-[#E5E0D5] bg-white p-6">
                <div className="flex flex-wrap items-start justify-between gap-4 border-b border-dashed border-[#E5E0D5] pb-4">
                  <div>
                    <div className="flex items-center gap-2">
                      <span className="font-mono-num rounded bg-[#16181D] px-2 py-0.5 text-xs font-semibold text-white">
                        {lotDetail.product.uid}
                      </span>
                      <span className="font-mono-num text-xs text-[#5C616B]">
                        {lotDetail.product.category} · {lotDetail.product.family}
                      </span>
                      {lotDetail.product.moistureSensitive && (
                        <span className="inline-flex items-center gap-1 rounded bg-[#FEF7E6] px-2 py-0.5 font-mono-num text-[10px] font-semibold text-[#B86B00]">
                          <Droplets className="h-3 w-3" /> Moisture Sensitive
                        </span>
                      )}
                    </div>
                    <h2 className="font-display mt-2 text-2xl font-semibold text-[#16181D]">
                      {lotDetail.product.name}
                    </h2>
                  </div>

                  <div className="text-right">
                    <span className="font-mono-num text-[11px] uppercase text-[#5C616B]">
                      Cutoff Date ({lotDetail.minDays}d buffer)
                    </span>
                    <p className="font-mono-num text-sm font-semibold text-[#16181D]">
                      &gt; {lotDetail.cutoffDate}
                    </p>
                  </div>
                </div>

                {lotDetail.selectedLot ? (
                  <div className="mt-5 rounded-lg border border-[#146C43]/30 bg-[#ECF7F1]/70 p-4">
                    <div className="flex flex-wrap items-center justify-between gap-4">
                      <div>
                        <span className="inline-flex items-center gap-1.5 font-mono-num text-[11px] font-semibold uppercase tracking-wider text-[#146C43]">
                          <PackageCheck className="h-4 w-4" />
                          Recommended Next-Expiring Pick Lot (FEFO)
                        </span>
                        <div className="mt-2 flex flex-wrap items-baseline gap-4">
                          <span className="font-mono-num text-2xl font-bold text-[#16181D]">
                            {lotDetail.selectedLot.lotNumber}
                          </span>
                          <span className="font-mono-num text-xs text-[#5C616B]">
                            UID: {lotDetail.selectedLot.uid}
                          </span>
                        </div>
                      </div>

                      <div className="grid grid-cols-3 gap-5 text-right">
                        <div>
                          <div className="text-[11px] text-[#5C616B]">Pick Qty</div>
                          <div className="font-mono-num text-lg font-semibold text-[#16181D]">
                            {formatNumber(lotDetail.selectedLot.quantity)}{' '}
                            <span className="text-xs font-normal">{lotDetail.selectedLot.uom}</span>
                          </div>
                        </div>
                        <div>
                          <div className="text-[11px] text-[#5C616B]">Expires</div>
                          <div className="font-mono-num text-lg font-semibold text-[#16181D]">
                            {lotDetail.selectedLot.expirationDate.slice(0, 10)}
                          </div>
                        </div>
                        <div>
                          <div className="text-[11px] text-[#5C616B]">Remaining</div>
                          <div className="font-mono-num text-lg font-semibold text-[#146C43]">
                            {lotDetail.selectedLot.daysRemaining}d
                          </div>
                        </div>
                      </div>
                    </div>
                  </div>
                ) : (
                  <div className="mt-5 rounded-lg border border-[#C83219]/30 bg-[#FDF1EE] p-4 text-sm text-[#C83219]">
                    <AlertOctagon className="mr-2 inline h-4 w-4" />
                    No valid shippable lot available beyond {lotDetail.cutoffDate}.
                  </div>
                )}

                {/* Summary Strip */}
                <div className="mt-4 grid grid-cols-2 gap-3 sm:grid-cols-4">
                  <div className="rounded-lg bg-[#F6F4EF] p-3">
                    <div className="text-[11px] text-[#5C616B]">Shippable (&gt;{lotDetail.minDays}d)</div>
                    <div className="font-mono-num mt-0.5 text-lg font-semibold text-[#146C43]">
                      {formatNumber(lotDetail.summary.shippableQty)}
                    </div>
                  </div>
                  <div className="rounded-lg bg-[#F6F4EF] p-3">
                    <div className="text-[11px] text-[#5C616B]">Expiring &le;{lotDetail.minDays}d</div>
                    <div className="font-mono-num mt-0.5 text-lg font-semibold text-[#B86B00]">
                      {formatNumber(lotDetail.summary.expiringSoonQty)}
                    </div>
                  </div>
                  <div className="rounded-lg bg-[#F6F4EF] p-3">
                    <div className="text-[11px] text-[#5C616B]">Expired</div>
                    <div className="font-mono-num mt-0.5 text-lg font-semibold text-[#C83219]">
                      {formatNumber(lotDetail.summary.expiredQty)}
                    </div>
                  </div>
                  <div className="rounded-lg bg-[#F6F4EF] p-3">
                    <div className="text-[11px] text-[#5C616B]">Humidity Penalty</div>
                    <div className="font-mono-num mt-0.5 text-lg font-semibold text-[#16181D]">
                      {lotDetail.warehouseHumidity.humidityPenaltyDays > 0
                        ? `-${lotDetail.warehouseHumidity.humidityPenaltyDays}d`
                        : 'None'}
                    </div>
                  </div>
                </div>
              </div>

              {/* Chronological Lot Audit Trail */}
              <div className="rounded-xl border border-[#E5E0D5] bg-white p-6">
                <h3 className="font-display text-lg font-semibold text-[#16181D]">
                  Lot Audit Trail ({lotDetail.skippedLots.length} skipped,{' '}
                  {(lotDetail.selectedLot ? 1 : 0) + lotDetail.otherGoodLots.length} eligible)
                </h3>
                <p className="mt-0.5 text-xs text-[#5C616B]">
                  Every warehouse lot inspected in expiration order so pickers see why older lots were skipped
                </p>

                <div className="mt-4 overflow-x-auto rounded-lg border border-[#E5E0D5]">
                  <table className="w-full text-left text-xs">
                    <thead className="bg-[#EFECE4] font-mono-num text-[10px] uppercase text-[#5C616B]">
                      <tr>
                        <th className="px-3.5 py-2.5">Lot</th>
                        <th className="px-3.5 py-2.5">Expiration</th>
                        <th className="px-3.5 py-2.5 text-right">Qty</th>
                        <th className="px-3.5 py-2.5 text-right">Days</th>
                        <th className="px-3.5 py-2.5">Disposition</th>
                      </tr>
                    </thead>
                    <tbody className="divide-y divide-[#E5E0D5]">
                      {lotDetail.skippedLots.map((l) => (
                        <tr key={l.uid} className="bg-[#F6F4EF]/40">
                          <td className="px-3.5 py-2.5 font-mono-num font-medium text-[#5C616B]">
                            {l.lotNumber}
                          </td>
                          <td className="px-3.5 py-2.5 font-mono-num text-[#5C616B]">
                            {l.expirationDate.slice(0, 10)}
                          </td>
                          <td className="px-3.5 py-2.5 text-right font-mono-num text-[#5C616B]">
                            {formatNumber(l.quantity)}
                          </td>
                          <td className="px-3.5 py-2.5 text-right font-mono-num text-[#5C616B]">
                            {l.daysRemaining ?? '—'}d
                          </td>
                          <td className="px-3.5 py-2.5">
                            <span
                              className={`inline-block rounded px-2 py-0.5 font-mono-num text-[10px] font-semibold ${
                                l.skipReason === 'EXPIRED'
                                  ? 'bg-[#FDF1EE] text-[#C83219]'
                                  : l.skipReason === 'OUT_OF_STOCK'
                                    ? 'bg-[#EFECE4] text-[#5C616B]'
                                    : 'bg-[#FEF7E6] text-[#B86B00]'
                              }`}
                            >
                              SKIP · {l.skipReason}
                            </span>
                          </td>
                        </tr>
                      ))}

                      {lotDetail.selectedLot && (
                        <tr className="bg-[#ECF7F1]/70">
                          <td className="px-3.5 py-2.5 font-mono-num font-bold text-[#16181D]">
                            {lotDetail.selectedLot.lotNumber}
                          </td>
                          <td className="px-3.5 py-2.5 font-mono-num font-semibold text-[#16181D]">
                            {lotDetail.selectedLot.expirationDate.slice(0, 10)}
                          </td>
                          <td className="px-3.5 py-2.5 text-right font-mono-num font-semibold text-[#16181D]">
                            {formatNumber(lotDetail.selectedLot.quantity)}
                          </td>
                          <td className="px-3.5 py-2.5 text-right font-mono-num font-semibold text-[#146C43]">
                            {lotDetail.selectedLot.daysRemaining}d
                          </td>
                          <td className="px-3.5 py-2.5">
                            <span className="inline-block rounded bg-[#146C43] px-2 py-0.5 font-mono-num text-[10px] font-semibold text-white">
                              PICK FIRST (FEFO)
                            </span>
                          </td>
                        </tr>
                      )}

                      {lotDetail.otherGoodLots.map((l) => (
                        <tr key={l.uid}>
                          <td className="px-3.5 py-2.5 font-mono-num text-[#16181D]">
                            {l.lotNumber}
                          </td>
                          <td className="px-3.5 py-2.5 font-mono-num text-[#16181D]">
                            {l.expirationDate.slice(0, 10)}
                          </td>
                          <td className="px-3.5 py-2.5 text-right font-mono-num text-[#16181D]">
                            {formatNumber(l.quantity)}
                          </td>
                          <td className="px-3.5 py-2.5 text-right font-mono-num text-[#5C616B]">
                            {l.daysRemaining}d
                          </td>
                          <td className="px-3.5 py-2.5">
                            <span className="inline-block rounded bg-[#EFECE4] px-2 py-0.5 font-mono-num text-[10px] text-[#5C616B]">
                              RESERVE
                            </span>
                          </td>
                        </tr>
                      ))}
                    </tbody>
                  </table>
                </div>
              </div>
            </>
          )}

          {mode === 'basket' && basketPlan && (
            <>
              <div className="rounded-xl border border-[#E5E0D5] bg-white p-6">
                <div className="flex flex-wrap items-start justify-between gap-4 border-b border-[#E5E0D5] pb-4">
                  <div>
                    <span className="font-mono-num rounded bg-[#16181D] px-2 py-0.5 text-xs font-semibold text-white">
                      {basketPlan.basket.uid}
                    </span>
                    <h2 className="font-display mt-2 text-2xl font-semibold text-[#16181D]">
                      {basketPlan.basket.name}
                    </h2>
                    <p className="mt-1 text-xs text-[#5C616B]">
                      BOM packability with {basketPlan.minDays}-day shelf-life filter
                    </p>
                  </div>

                  <div className="flex items-center gap-6">
                    <div className="text-right">
                      <div className="text-[11px] uppercase tracking-wider text-[#5C616B]">
                        Max Packable
                      </div>
                      <div className="font-display text-3xl font-semibold text-[#16181D]">
                        {basketPlan.maxPackableBaskets}
                      </div>
                    </div>
                    <div className="text-right">
                      <div className="text-[11px] uppercase tracking-wider text-[#5C616B]">
                        Open Demand
                      </div>
                      <div className="font-mono-num text-xl font-semibold text-[#16181D]">
                        {formatNumber(basketPlan.openDemandQty)} baskets
                      </div>
                      <div className="font-mono-num text-xs text-[#5C616B]">
                        {formatCurrency(basketPlan.openDemandValue)}
                      </div>
                    </div>
                  </div>
                </div>

                {basketPlan.bottleneck && (
                  <div className="mt-4 rounded-lg border border-[#C83219]/25 bg-[#FDF1EE] px-4 py-3 text-xs text-[#C83219]">
                    <strong>Limiting Component:</strong> {basketPlan.bottleneck.itemId} (
                    {basketPlan.bottleneck.name}) — only{' '}
                    <span className="font-mono-num font-semibold">
                      {basketPlan.bottleneck.shippableQty}
                    </span>{' '}
                    shippable units available ({basketPlan.bottleneck.requiredPerBasket}/basket),
                    capping assembly at{' '}
                    <span className="font-mono-num font-semibold">
                      {basketPlan.bottleneck.supportedBaskets}
                    </span>{' '}
                    baskets.
                  </div>
                )}

                <div className="mt-4 overflow-x-auto rounded-lg border border-[#E5E0D5]">
                  <table className="w-full text-left text-xs">
                    <thead className="bg-[#EFECE4] font-mono-num text-[10px] uppercase text-[#5C616B]">
                      <tr>
                        <th className="px-3 py-2.5">Part</th>
                        <th className="px-3 py-2.5 text-right">Per Basket</th>
                        <th className="px-3 py-2.5 text-right">Shippable</th>
                        <th className="px-3 py-2.5 text-right">Supports</th>
                        <th className="px-3 py-2.5">Next FEFO Lot</th>
                        <th className="px-3 py-2.5">Inbound Supply</th>
                      </tr>
                    </thead>
                    <tbody className="divide-y divide-[#E5E0D5]">
                      {basketPlan.components.map((c) => {
                        const isBn = basketPlan.bottleneck?.itemId === c.itemId;
                        return (
                          <tr key={c.bomId} className={isBn ? 'bg-[#FDF1EE]/60' : ''}>
                            <td className="px-3 py-2.5">
                              <button
                                type="button"
                                onClick={() => {
                                  setSelectedPartId(c.itemId);
                                  setMode('component');
                                }}
                                className="text-left hover:underline"
                              >
                                <span className="font-mono-num font-semibold text-[#16181D]">
                                  {c.itemId}
                                </span>
                                <div className="text-[#5C616B]">{c.name}</div>
                              </button>
                            </td>
                            <td className="px-3 py-2.5 text-right font-mono-num">
                              {c.requiredPerBasket}
                            </td>
                            <td className="px-3 py-2.5 text-right font-mono-num font-semibold">
                              {formatNumber(c.shippableQty)}
                            </td>
                            <td className="px-3 py-2.5 text-right font-mono-num font-semibold">
                              <span className={isBn ? 'text-[#C83219]' : 'text-[#16181D]'}>
                                {c.basketsSupported}
                              </span>
                            </td>
                            <td className="px-3 py-2.5 font-mono-num">
                              {c.selectedLot ? (
                                <span>
                                  {c.selectedLot.lotNumber}{' '}
                                  <span className="text-[#5C616B]">
                                    ({c.selectedLot.expirationDate.slice(0, 10)})
                                  </span>
                                </span>
                              ) : (
                                <span className="text-[#C83219]">None</span>
                              )}
                            </td>
                            <td className="px-3 py-2.5 font-mono-num text-[11px]">
                              {c.inboundShipments.length === 0 ? (
                                <span className="text-[#5C616B]">—</span>
                              ) : (
                                c.inboundShipments.slice(0, 1).map((s, i) => (
                                  <span
                                    key={i}
                                    className={s.delayed ? 'text-[#C83219]' : 'text-[#146C43]'}
                                  >
                                    {s.supplierId} ETA {s.eta} {s.delayed ? '(LATE)' : ''}
                                  </span>
                                ))
                              )}
                            </td>
                          </tr>
                        );
                      })}
                    </tbody>
                  </table>
                </div>
              </div>
            </>
          )}

          {/* Collapsible Live IRIS REST API Inspector */}
          <div className="rounded-xl border border-[#E5E0D5] bg-white">
            <button
              type="button"
              onClick={() => setApiOpen((v) => !v)}
              className="flex w-full items-center justify-between px-5 py-3 text-left text-xs font-medium text-[#5C616B] hover:text-[#16181D]"
            >
              <span className="inline-flex items-center gap-2 font-mono-num">
                {apiOpen ? <ChevronDown className="h-4 w-4" /> : <ChevronRight className="h-4 w-4" />}
                IRIS REST API Inspector · <strong className="text-[#16181D]">{apiEndpoint}</strong>
              </span>
              {loadingDetail && <span className="font-mono-num text-[11px]">Loading…</span>}
            </button>
            {apiOpen && (
              <div className="border-t border-[#E5E0D5] bg-[#16181D] p-4 text-[#F6F4EF]">
                <div className="mb-2 flex items-center justify-between">
                  <code className="font-mono-num text-[11px] text-[#E5E0D5]">
                    curl -s &quot;http://localhost:52773{apiEndpoint}&quot;
                  </code>
                  <button
                    type="button"
                    onClick={handleCopyCurl}
                    className="inline-flex items-center gap-1 rounded border border-white/20 px-2 py-0.5 text-[11px] text-white hover:bg-white/10"
                  >
                    {copied ? <Check className="h-3 w-3" /> : <Copy className="h-3 w-3" />}
                    {copied ? 'Copied' : 'Copy curl'}
                  </button>
                </div>
                <pre className="max-h-56 overflow-auto font-mono-num text-[11px] leading-relaxed text-[#EFECE4]">
                  {JSON.stringify(mode === 'component' ? lotDetail : basketPlan, null, 2)}
                </pre>
              </div>
            )}
          </div>
        </section>
      </div>
    </div>
  );
}
