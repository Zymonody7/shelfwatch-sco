import { X, Database, Activity } from 'lucide-react';
import { formatCurrency, formatNumber, type ScoKpi } from '../api/client';

interface ScoKpiDrawerProps {
  open: boolean;
  onClose: () => void;
  kpis: ScoKpi[];
}

export function ScoKpiDrawer({ open, onClose, kpis }: ScoKpiDrawerProps) {
  if (!open) return null;

  return (
    <div className="fixed inset-0 z-50 flex justify-end bg-[#16181D]/25 backdrop-blur-[1px]">
      <div className="flex h-full w-full max-w-xl flex-col border-l border-[#E5E0D5] bg-[#F6F4EF] shadow-2xl">
        <div className="flex items-center justify-between border-b border-[#E5E0D5] bg-white px-6 py-4">
          <div>
            <p className="font-mono-num text-[11px] uppercase tracking-[0.08em] text-[#5C616B]">
              /api/SC/scbi/v1/kpi/definitions
            </p>
            <h2 className="font-display text-xl font-semibold text-[#16181D]">
              Live SCO Business KPIs ({kpis.length})
            </h2>
          </div>
          <button
            type="button"
            onClick={onClose}
            className="rounded-md border border-[#E5E0D5] p-1.5 text-[#5C616B] hover:bg-[#EFECE4] hover:text-[#16181D]"
            aria-label="Close SCO KPI drawer"
          >
            <X className="h-4 w-4" />
          </button>
        </div>

        <div className="flex-1 space-y-4 overflow-y-auto p-6">
          {kpis.map((kpi) => {
            const topVal = kpi.values[0];
            return (
              <div
                key={kpi.name}
                className="rounded-lg border border-[#E5E0D5] bg-white p-4"
              >
                <div className="flex items-start justify-between gap-3">
                  <div>
                    <div className="flex items-center gap-2">
                      <span className="font-mono-num text-xs font-semibold text-[#16181D]">
                        {kpi.name}
                      </span>
                      {kpi.issueKpi && (
                        <span className="rounded bg-[#FDF1EE] px-1.5 py-0.5 font-mono-num text-[10px] font-medium text-[#C83219]">
                          ISSUE-ENABLED
                        </span>
                      )}
                    </div>
                    <p className="mt-1 text-xs text-[#5C616B]">{kpi.description}</p>
                  </div>
                  <span className="shrink-0 rounded bg-[#EFECE4] px-2 py-0.5 font-mono-num text-[11px] text-[#16181D]">
                    {kpi.valueType}
                  </span>
                </div>

                <div className="mt-3 flex flex-wrap items-center gap-3 border-t border-[#E5E0D5] pt-2.5 font-mono-num text-[11px] text-[#5C616B]">
                  <span className="inline-flex items-center gap-1">
                    <Database className="h-3 w-3" />
                    Cube: <strong className="text-[#16181D]">{kpi.cube}</strong>
                  </span>
                  <span className="inline-flex items-center gap-1">
                    <Activity className="h-3 w-3" />
                    Measure: <strong className="text-[#16181D]">{kpi.measure || '%COUNT'}</strong>
                  </span>
                  {kpi.warningThreshold !== undefined && (
                    <span>
                      Thresholds: Watch {kpi.watchingThreshold} / Warn {kpi.warningThreshold}
                    </span>
                  )}
                </div>

                {kpi.values.length === 1 && topVal && (
                  <div className="mt-3 flex items-baseline justify-between rounded bg-[#F6F4EF] px-3 py-2">
                    <span className="text-xs text-[#5C616B]">Current Live SCO Value</span>
                    <span className="font-mono-num text-base font-semibold text-[#16181D]">
                      {kpi.valueType === 'percentage'
                        ? `${topVal.value}% (${formatNumber(topVal.details?.rawValue ?? 0)} / ${formatNumber(topVal.details?.baseValue ?? 0)})`
                        : topVal.value}
                    </span>
                  </div>
                )}

                {kpi.values.length > 1 && (
                  <div className="mt-3 max-h-44 overflow-y-auto rounded border border-[#E5E0D5]">
                    <table className="w-full text-left text-xs">
                      <thead className="bg-[#EFECE4] font-mono-num text-[10px] uppercase text-[#5C616B]">
                        <tr>
                          <th className="px-3 py-1.5">Dimension</th>
                          <th className="px-3 py-1.5 text-right">Value</th>
                        </tr>
                      </thead>
                      <tbody className="divide-y divide-[#E5E0D5]">
                        {kpi.values.map((row) => (
                          <tr key={row.label}>
                            <td className="px-3 py-1.5 text-[#16181D]">{row.label}</td>
                            <td className="px-3 py-1.5 text-right font-mono-num font-medium text-[#16181D]">
                              {kpi.valueType === 'percentage'
                                ? `${row.value}%`
                                : kpi.name.includes('Revenue')
                                  ? formatCurrency(row.value ?? 0)
                                  : formatNumber(row.value ?? 0)}
                            </td>
                          </tr>
                        ))}
                      </tbody>
                    </table>
                  </div>
                )}
              </div>
            );
          })}
        </div>
      </div>
    </div>
  );
}
