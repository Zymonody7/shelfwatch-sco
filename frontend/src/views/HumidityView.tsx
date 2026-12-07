import { useEffect, useState } from 'react';
import {
  CloudRain,
  AlertTriangle,
  RotateCcw,
  Radio,
  CheckCircle2,
  Thermometer,
  Droplets,
} from 'lucide-react';
import {
  AreaChart,
  Area,
  XAxis,
  YAxis,
  Tooltip,
  ResponsiveContainer,
  ReferenceLine,
  CartesianGrid,
} from 'recharts';
import {
  formatNumber,
  getHumidity,
  ingestHumidity,
  resolveIssue,
  type HumidityResponse,
} from '../api/client';

interface HumidityViewProps {
  onStatusChanged: () => Promise<void>;
}

export function HumidityView({ onStatusChanged }: HumidityViewProps) {
  const [data, setData] = useState<HumidityResponse | null>(null);
  const [busyMode, setBusyMode] = useState<string | null>(null);
  const [bannerMsg, setBannerMsg] = useState<string | null>(null);
  const [resolvingId, setResolvingId] = useState<string | null>(null);

  async function load() {
    const res = await getHumidity();
    setData(res);
  }

  useEffect(() => {
    load().catch(console.error);
  }, []);

  async function handleAction(mode: 'live' | 'storm' | 'reset') {
    setBusyMode(mode);
    setBannerMsg(null);
    try {
      const res = await ingestHumidity(mode, 78);
      if (mode === 'storm') {
        setBannerMsg(
          `Storm reading ingested via Interoperability (78.0% RH) — SCO Issue ${String(res.issueUid || '')} active.`,
        );
      } else if (mode === 'live') {
        setBannerMsg(
          `Fetched Harrisburg weather via ${String(res.source || 'Open-Meteo')}: ${String(res.humidityPct)}% RH, ${String(res.temperatureC)}°C.`,
        );
      } else {
        setBannerMsg('Restored 48-hour baseline telemetry and cleared simulated HumidityRisk issues.');
      }
      await load();
      await onStatusChanged();
    } finally {
      setBusyMode(null);
    }
  }

  async function handleResolve(uid: string) {
    setResolvingId(uid);
    try {
      await resolveIssue(
        uid,
        'Zone-B dehumidifiers engaged and candy cane / cookie pallets sealed',
        'manual',
      );
      await load();
      await onStatusChanged();
    } finally {
      setResolvingId(null);
    }
  }

  if (!data) {
    return (
      <div className="rounded-xl border border-[#E5E0D5] bg-white p-10 text-center text-sm text-[#5C616B]">
        Loading Harrisburg warehouse humidity telemetry…
      </div>
    );
  }

  const latest = data.latest;
  const hum = latest?.humidityPct ?? 0;
  const isDanger = hum >= data.location.warningThresholdPct;
  const isWatch = !isDanger && hum >= data.location.watchThresholdPct;

  const chartSeries = data.series.map((r) => ({
    ...r,
    shortTime: r.recordedAt.slice(5, 16),
  }));

  return (
    <div className="space-y-6 animate-rise">
      {/* Telemetry Banner */}
      <section className="rounded-xl border border-[#E5E0D5] bg-white p-6">
        <div className="flex flex-col justify-between gap-5 lg:flex-row lg:items-center">
          <div>
            <p className="font-mono-num text-[11px] uppercase tracking-[0.08em] text-[#5C616B]">
              Task 3 · Weather Data Integration, Business KPI &amp; SCO Issue Management
            </p>
            <h1 className="font-display mt-1 text-3xl font-semibold text-[#16181D]">
              {data.location.name}
            </h1>
            <p className="mt-1 font-mono-num text-xs text-[#5C616B]">
              {data.location.uid} · {data.location.city} ({data.location.coordinates})
            </p>
          </div>

          <div className="flex flex-wrap items-center gap-6">
            <div className="flex items-center gap-3">
              <div
                className={`flex h-12 w-12 items-center justify-center rounded-xl ${
                  isDanger
                    ? 'bg-[#FDF1EE] text-[#C83219]'
                    : isWatch
                      ? 'bg-[#FEF7E6] text-[#B86B00]'
                      : 'bg-[#ECF7F1] text-[#146C43]'
                }`}
              >
                <Droplets className="h-6 w-6" />
              </div>
              <div>
                <div className="text-[11px] uppercase tracking-wider text-[#5C616B]">
                  Relative Humidity
                </div>
                <div className="flex items-baseline gap-2">
                  <span className="font-display text-3xl font-semibold text-[#16181D]">
                    {hum.toFixed(1)}%
                  </span>
                  <span
                    className={`rounded px-1.5 py-0.5 font-mono-num text-[11px] font-semibold ${
                      isDanger
                        ? 'bg-[#FDF1EE] text-[#C83219]'
                        : isWatch
                          ? 'bg-[#FEF7E6] text-[#B86B00]'
                          : 'bg-[#ECF7F1] text-[#146C43]'
                    }`}
                  >
                    {latest?.riskLevel}
                  </span>
                </div>
              </div>
            </div>

            <div className="border-l border-[#E5E0D5] pl-5">
              <div className="flex items-center gap-1 text-[11px] uppercase tracking-wider text-[#5C616B]">
                <Thermometer className="h-3.5 w-3.5" /> Temp / Dew Point
              </div>
              <div className="font-mono-num mt-1 text-lg font-semibold text-[#16181D]">
                {latest?.temperatureC.toFixed(1)}°C{' '}
                <span className="text-sm font-normal text-[#5C616B]">
                  / {latest?.dewPointC.toFixed(1)}°C
                </span>
              </div>
              <div className="font-mono-num text-[10px] text-[#5C616B]">
                Source: {latest?.source}
              </div>
            </div>
          </div>
        </div>

        {/* Interoperability Triggers */}
        <div className="mt-5 flex flex-wrap items-center justify-between gap-3 border-t border-[#E5E0D5] pt-4">
          <div className="flex flex-wrap items-center gap-2.5">
            <button
              type="button"
              disabled={busyMode !== null}
              onClick={() => handleAction('storm')}
              className="inline-flex items-center gap-2 rounded-lg bg-[#C83219] px-4 py-2 text-xs font-semibold text-white transition hover:bg-[#A62813] disabled:opacity-50"
            >
              <CloudRain className="h-4 w-4" />
              {busyMode === 'storm' ? 'Ingesting Storm…' : 'Simulate Winter Storm (78% RH)'}
            </button>

            <button
              type="button"
              disabled={busyMode !== null}
              onClick={() => handleAction('live')}
              className="inline-flex items-center gap-2 rounded-lg border border-[#E5E0D5] bg-[#16181D] px-4 py-2 text-xs font-semibold text-white transition hover:bg-[#2C3038] disabled:opacity-50"
            >
              <Radio className="h-4 w-4" />
              {busyMode === 'live' ? 'Polling Open-Meteo…' : 'Fetch Live Harrisburg Weather'}
            </button>

            <button
              type="button"
              disabled={busyMode !== null}
              onClick={() => handleAction('reset')}
              className="inline-flex items-center gap-1.5 rounded-lg border border-[#E5E0D5] bg-white px-3.5 py-2 text-xs font-medium text-[#16181D] transition hover:border-[#16181D] disabled:opacity-50"
            >
              <RotateCcw className="h-3.5 w-3.5" />
              Reset Baseline
            </button>
          </div>

          <span className="font-mono-num text-[11px] text-[#5C616B]">
            Pipeline: WeatherPollService → HumidityAlertProcess → SC.Data.Issue
          </span>
        </div>

        {bannerMsg && (
          <div className="mt-3 rounded-lg border border-[#E5E0D5] bg-[#F6F4EF] px-4 py-2.5 text-xs font-medium text-[#16181D]">
            {bannerMsg}
          </div>
        )}
      </section>

      {/* Humidity Chart */}
      <section className="rounded-xl border border-[#E5E0D5] bg-white p-6">
        <div className="mb-4 flex flex-wrap items-baseline justify-between gap-2">
          <div>
            <h2 className="font-display text-xl font-semibold text-[#16181D]">
              Warehouse Humidity Timeline (% RH)
            </h2>
            <p className="text-xs text-[#5C616B]">
              48h Harrisburg baseline plus live/simulated Interoperability ingestion events
            </p>
          </div>
          <div className="flex items-center gap-4 font-mono-num text-[11px]">
            <span className="text-[#B86B00]">— 60% Watch</span>
            <span className="text-[#C83219]">— 65% Issue Threshold</span>
          </div>
        </div>

        <div className="h-[260px] w-full">
          <ResponsiveContainer width="100%" height="100%">
            <AreaChart data={chartSeries} margin={{ top: 10, right: 36, left: 0, bottom: 0 }}>
              <defs>
                <linearGradient id="humGrad" x1="0" y1="0" x2="0" y2="1">
                  <stop offset="5%" stopColor={isDanger ? '#C83219' : '#16181D'} stopOpacity={0.2} />
                  <stop offset="95%" stopColor={isDanger ? '#C83219' : '#16181D'} stopOpacity={0.01} />
                </linearGradient>
              </defs>
              <CartesianGrid strokeDasharray="3 3" vertical={false} stroke="#EFECE4" />
              <XAxis
                dataKey="shortTime"
                minTickGap={36}
                tick={{ fontSize: 10, fill: '#5C616B', fontFamily: 'JetBrains Mono' }}
                axisLine={{ stroke: '#E5E0D5' }}
                tickLine={false}
              />
              <YAxis
                domain={[35, 100]}
                tickFormatter={(v) => `${v}%`}
                tick={{ fontSize: 11, fill: '#5C616B', fontFamily: 'JetBrains Mono' }}
                axisLine={false}
                tickLine={false}
              />
              <Tooltip
                contentStyle={{
                  backgroundColor: '#FFFFFF',
                  borderColor: '#E5E0D5',
                  borderRadius: 8,
                  fontSize: 12,
                }}
                formatter={(value: number) => [`${value}% RH`, 'Humidity']}
              />
              <ReferenceLine y={60} stroke="#D98200" strokeDasharray="4 4" />
              <ReferenceLine y={65} stroke="#C83219" strokeDasharray="4 4" />
              <Area
                type="monotone"
                dataKey="humidityPct"
                stroke={isDanger ? '#C83219' : '#16181D'}
                strokeWidth={2}
                fill="url(#humGrad)"
              />
            </AreaChart>
          </ResponsiveContainer>
        </div>
      </section>

      {/* Bottom 2-Col: Exposed Stock + SCO Humidity Issues */}
      <section className="grid grid-cols-1 gap-6 lg:grid-cols-12">
        <div className="rounded-xl border border-[#E5E0D5] bg-white p-6 lg:col-span-6">
          <h2 className="font-display text-xl font-semibold text-[#16181D]">
            Moisture-Sensitive Stock Exposed
          </h2>
          <p className="mt-0.5 text-xs text-[#5C616B]">
            Parts flagged for accelerated shelf-life loss when Harrisburg RH exceeds 65%
          </p>

          <div className="mt-4 overflow-x-auto rounded-lg border border-[#E5E0D5]">
            <table className="w-full text-left text-xs">
              <thead className="bg-[#EFECE4] font-mono-num text-[10px] uppercase text-[#5C616B]">
                <tr>
                  <th className="px-3 py-2">Part</th>
                  <th className="px-3 py-2">Risk</th>
                  <th className="px-3 py-2 text-right">On-Hand</th>
                  <th className="px-3 py-2">Failure Mode</th>
                </tr>
              </thead>
              <tbody className="divide-y divide-[#E5E0D5]">
                {data.exposedParts.map((ep) => (
                  <tr key={ep.productId}>
                    <td className="px-3 py-2">
                      <span className="font-mono-num font-semibold text-[#16181D]">
                        {ep.productId}
                      </span>
                      <div className="text-[#5C616B]">{ep.name}</div>
                    </td>
                    <td className="px-3 py-2">
                      <span
                        className={`rounded px-1.5 py-0.5 font-mono-num text-[10px] font-semibold uppercase ${
                          ep.sensitivity === 'high'
                            ? 'bg-[#FDF1EE] text-[#C83219]'
                            : 'bg-[#FEF7E6] text-[#B86B00]'
                        }`}
                      >
                        {ep.sensitivity}
                      </span>
                    </td>
                    <td className="px-3 py-2 text-right font-mono-num font-semibold text-[#16181D]">
                      {formatNumber(ep.onHandQty)}
                    </td>
                    <td className="px-3 py-2 text-[#5C616B]">{ep.reason}</td>
                  </tr>
                ))}
              </tbody>
            </table>
          </div>
        </div>

        <div className="rounded-xl border border-[#E5E0D5] bg-white p-6 lg:col-span-6">
          <div className="flex items-center justify-between">
            <div>
              <h2 className="font-display text-xl font-semibold text-[#16181D]">
                SCO Humidity Issues Log
              </h2>
              <p className="mt-0.5 text-xs text-[#5C616B]">
                Triggered automatically by ShelfWatch.Interop.HumidityAlertProcess
              </p>
            </div>
            <span className="font-mono-num rounded bg-[#EFECE4] px-2 py-0.5 text-xs font-medium text-[#16181D]">
              {data.humidityIssues.length} logged
            </span>
          </div>

          {data.humidityIssues.length === 0 ? (
            <div className="mt-6 flex flex-col items-center justify-center rounded-lg border border-dashed border-[#E5E0D5] bg-[#F6F4EF]/50 py-12 text-center">
              <CheckCircle2 className="h-8 w-8 text-[#146C43]" />
              <p className="mt-2 text-sm font-medium text-[#16181D]">
                No HumidityRisk issues currently raised
              </p>
              <p className="mt-1 max-w-sm text-xs text-[#5C616B]">
                Click <strong>Simulate Winter Storm (78% RH)</strong> or{' '}
                <strong>Fetch Live Harrisburg Weather</strong> above to trigger the IRIS
                Interoperability alert pipeline.
              </p>
            </div>
          ) : (
            <div className="mt-4 space-y-3">
              {data.humidityIssues.map((iss) => {
                const isOpen = iss.status === 'open';
                return (
                  <div
                    key={iss.uid}
                    className={`rounded-lg border p-4 ${
                      isOpen
                        ? 'border-[#C83219]/35 bg-[#FDF1EE]/60'
                        : 'border-[#E5E0D5] bg-[#F6F4EF]/50'
                    }`}
                  >
                    <div className="flex items-center justify-between gap-2">
                      <span
                        className={`inline-flex items-center gap-1.5 font-mono-num text-xs font-semibold ${
                          isOpen ? 'text-[#C83219]' : 'text-[#146C43]'
                        }`}
                      >
                        {isOpen ? (
                          <AlertTriangle className="h-3.5 w-3.5" />
                        ) : (
                          <CheckCircle2 className="h-3.5 w-3.5" />
                        )}
                        {iss.uid}
                      </span>
                      <span
                        className={`rounded px-2 py-0.5 font-mono-num text-[10px] font-semibold uppercase ${
                          isOpen
                            ? 'bg-[#C83219] text-white'
                            : 'bg-[#ECF7F1] text-[#146C43]'
                        }`}
                      >
                        {iss.status}
                      </span>
                    </div>
                    <p className="mt-2 text-xs leading-relaxed text-[#16181D]">
                      {iss.description}
                    </p>
                    <div className="mt-2 flex flex-wrap items-center justify-between gap-2 font-mono-num text-[10px] text-[#5C616B]">
                      <span>Source: {iss.source} · Sev {iss.severity}</span>
                      <span>Created: {iss.createdAt}</span>
                    </div>
                    {isOpen ? (
                      <div className="mt-3 flex justify-end">
                        <button
                          type="button"
                          disabled={resolvingId === iss.uid}
                          onClick={() => handleResolve(iss.uid)}
                          className="rounded bg-[#16181D] px-3 py-1.5 text-xs font-semibold text-white transition hover:bg-[#2C3038] disabled:opacity-50"
                        >
                          {resolvingId === iss.uid ? 'Closing…' : 'Resolve & Close in SCO'}
                        </button>
                      </div>
                    ) : (
                      <div className="mt-2 border-t border-[#E5E0D5] pt-2 text-[11px] text-[#5C616B]">
                        Closed {iss.closedAt}: {iss.resolutionNote}
                      </div>
                    )}
                  </div>
                );
              })}
            </div>
          )}
        </div>
      </section>
    </div>
  );
}
