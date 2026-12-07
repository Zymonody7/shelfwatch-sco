import { useState } from 'react';
import { ArrowDown, ArrowUp, Check, ExternalLink, FileDown, X } from 'lucide-react';
import { exportPdfReport } from '../api/client';

export interface ReportWidgetOption {
  id: string;
  label: string;
  source: string;
  enabled: boolean;
}

const DEFAULT_WIDGETS: ReportWidgetOption[] = [
  {
    id: 'kpis',
    label: 'Executive Warehouse Snapshot & 5 SCO KPIs',
    source: '/api/SC/scbi/v1',
    enabled: true,
  },
  {
    id: 'actions',
    label: 'Before 9:00 AM Priority Actions & Open SCO Issues',
    source: 'SC.Data.Issue',
    enabled: true,
  },
  {
    id: 'revenue',
    label: 'Total Revenue by Gift Basket ($)',
    source: 'ShelfWatchRevenueCube',
    enabled: true,
  },
  {
    id: 'suppliers',
    label: 'Supplier On-Time Delivery Scorecard (%)',
    source: 'SupplyShipmentCube',
    enabled: true,
  },
  {
    id: 'humidity',
    label: 'Harrisburg Warehouse Humidity & Moisture Risk',
    source: 'ShelfWatchHumidityCube',
    enabled: true,
  },
  {
    id: 'fefo',
    label: 'Gift Basket BOM Bottlenecks & FEFO Picks',
    source: 'ShelfWatchInventoryCube',
    enabled: true,
  },
];

interface PdfReportModalProps {
  open: boolean;
  onClose: () => void;
}

export function PdfReportModal({ open, onClose }: PdfReportModalProps) {
  const [title, setTitle] = useState('CrunchCo Monday Morning Dispatch');
  const [widgets, setWidgets] = useState<ReportWidgetOption[]>(DEFAULT_WIDGETS);
  const [exporting, setExporting] = useState(false);
  const [exportedMsg, setExportedMsg] = useState<string | null>(null);
  const [errorMsg, setErrorMsg] = useState<string | null>(null);

  if (!open) return null;

  function toggleWidget(id: string) {
    setWidgets((prev) =>
      prev.map((w) => (w.id === id ? { ...w, enabled: !w.enabled } : w)),
    );
  }

  function moveWidget(idx: number, delta: -1 | 1) {
    const nextIdx = idx + delta;
    if (nextIdx < 0 || nextIdx >= widgets.length) return;
    setWidgets((prev) => {
      const copy = [...prev];
      const [item] = copy.splice(idx, 1);
      copy.splice(nextIdx, 0, item);
      return copy;
    });
  }

  const selectedIds = widgets.filter((w) => w.enabled).map((w) => w.id);

  async function handleExport() {
    if (selectedIds.length === 0) return;
    setExporting(true);
    setErrorMsg(null);
    setExportedMsg(null);
    try {
      const blob = await exportPdfReport(title.trim() || 'CrunchCo Monday Morning Dispatch', selectedIds);
      const url = URL.createObjectURL(blob);
      const a = document.createElement('a');
      a.href = url;
      a.download = 'shelfwatch-iris-bi-report.pdf';
      document.body.appendChild(a);
      a.click();
      a.remove();
      URL.revokeObjectURL(url);
      setExportedMsg(`Downloaded shelfwatch-iris-bi-report.pdf (${(blob.size / 1024).toFixed(1)} KB, ${selectedIds.length} widgets)`);
    } catch (e) {
      setErrorMsg(e instanceof Error ? e.message : 'PDF generation failed');
    } finally {
      setExporting(false);
    }
  }

  return (
    <div className="fixed inset-0 z-50 flex items-center justify-center bg-[#16181D]/30 p-4 backdrop-blur-[1px]">
      <div className="w-full max-w-2xl overflow-hidden rounded-xl border border-[#E5E0D5] bg-[#F6F4EF] shadow-2xl">
        <div className="flex items-start justify-between border-b border-[#E5E0D5] bg-white px-6 py-4">
          <div>
            <div className="flex items-center gap-2">
              <span className="rounded bg-[#ECF7F1] px-2 py-0.5 font-mono-num text-[10px] font-semibold text-[#146C43]">
                IDEA DPI-I-282
              </span>
              <span className="font-mono-num text-[11px] text-[#5C616B]">
                POST /api/shelfwatch/v1/reports/pdf
              </span>
            </div>
            <h2 className="font-display mt-1 text-xl font-semibold text-[#16181D]">
              IRIS BI PDF Report Builder
            </h2>
            <p className="mt-0.5 text-xs text-[#5C616B]">
              Organize and reorder SCO dashboard widgets into a printable executive PDF briefing.
            </p>
          </div>
          <button
            type="button"
            onClick={onClose}
            className="rounded-md border border-[#E5E0D5] p-1.5 text-[#5C616B] hover:bg-[#EFECE4] hover:text-[#16181D]"
            aria-label="Close PDF report builder"
          >
            <X className="h-4 w-4" />
          </button>
        </div>

        <div className="space-y-4 p-6">
          <div>
            <label
              htmlFor="pdf-report-title"
              className="block font-mono-num text-[11px] uppercase tracking-wider text-[#5C616B]"
            >
              Report Title
            </label>
            <input
              id="pdf-report-title"
              type="text"
              value={title}
              onChange={(e) => setTitle(e.target.value)}
              className="mt-1.5 w-full rounded-lg border border-[#E5E0D5] bg-white px-3.5 py-2 text-sm font-medium text-[#16181D] focus:border-[#16181D] focus:outline-none"
            />
          </div>

          <div>
            <div className="mb-2 flex items-center justify-between">
              <span className="font-mono-num text-[11px] uppercase tracking-wider text-[#5C616B]">
                Ordered Widget List ({selectedIds.length} selected)
              </span>
              <span className="font-mono-num text-[11px] text-[#5C616B]">
                Use arrows to arrange print order
              </span>
            </div>

            <div className="divide-y divide-[#E5E0D5] overflow-hidden rounded-lg border border-[#E5E0D5] bg-white">
              {widgets.map((w, idx) => (
                <div
                  key={w.id}
                  className={`flex items-center justify-between gap-3 px-4 py-2.5 ${
                    w.enabled ? '' : 'bg-[#F6F4EF]/60 opacity-60'
                  }`}
                >
                  <label className="flex flex-1 cursor-pointer items-center gap-3">
                    <input
                      type="checkbox"
                      checked={w.enabled}
                      onChange={() => toggleWidget(w.id)}
                      className="h-4 w-4 accent-[#16181D]"
                    />
                    <div>
                      <div className="text-xs font-semibold text-[#16181D]">{w.label}</div>
                      <div className="font-mono-num text-[10px] text-[#5C616B]">{w.source}</div>
                    </div>
                  </label>

                  <div className="flex items-center gap-1">
                    <button
                      type="button"
                      disabled={idx === 0}
                      onClick={() => moveWidget(idx, -1)}
                      className="rounded border border-[#E5E0D5] p-1 text-[#5C616B] hover:border-[#16181D] hover:text-[#16181D] disabled:opacity-30"
                      aria-label={`Move ${w.id} up`}
                    >
                      <ArrowUp className="h-3.5 w-3.5" />
                    </button>
                    <button
                      type="button"
                      disabled={idx === widgets.length - 1}
                      onClick={() => moveWidget(idx, 1)}
                      className="rounded border border-[#E5E0D5] p-1 text-[#5C616B] hover:border-[#16181D] hover:text-[#16181D] disabled:opacity-30"
                      aria-label={`Move ${w.id} down`}
                    >
                      <ArrowDown className="h-3.5 w-3.5" />
                    </button>
                  </div>
                </div>
              ))}
            </div>
          </div>

          {exportedMsg && (
            <div className="flex items-center gap-2 rounded-lg border border-[#146C43]/30 bg-[#ECF7F1] px-3.5 py-2 text-xs font-medium text-[#146C43]">
              <Check className="h-4 w-4 shrink-0" />
              <span>{exportedMsg}</span>
            </div>
          )}

          {errorMsg && (
            <div className="rounded-lg border border-[#C83219]/30 bg-[#FDF1EE] px-3.5 py-2 text-xs font-medium text-[#C83219]">
              {errorMsg}
            </div>
          )}
        </div>

        <div className="flex flex-wrap items-center justify-between gap-3 border-t border-[#E5E0D5] bg-white px-6 py-3.5">
          <a
            href="https://ideas.intersystems.com/ideas/DPI-I-282"
            target="_blank"
            rel="noreferrer"
            className="inline-flex items-center gap-1 text-xs font-medium text-[#5C616B] hover:text-[#16181D] hover:underline"
          >
            <span>Implements InterSystems Idea DPI-I-282 (PDF reports for IRIS BI)</span>
            <ExternalLink className="h-3 w-3" />
          </a>

          <button
            type="button"
            disabled={exporting || selectedIds.length === 0}
            onClick={handleExport}
            className="inline-flex items-center gap-2 rounded-lg bg-[#16181D] px-4 py-2 text-xs font-semibold text-white transition hover:bg-[#2C3038] disabled:opacity-50"
          >
            <FileDown className="h-4 w-4" />
            <span>{exporting ? 'Generating PDF…' : 'Export PDF Report'}</span>
          </button>
        </div>
      </div>
    </div>
  );
}
