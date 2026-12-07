import { useCallback, useEffect, useState } from 'react';
import { getBrief, type BriefResponse, type TabId } from './api/client';
import { TopNav } from './components/TopNav';
import { ScoKpiDrawer } from './components/ScoKpiDrawer';
import { PdfReportModal } from './components/PdfReportModal';
import { MorningBriefView } from './views/MorningBriefView';
import { PickDeskView } from './views/PickDeskView';
import { SuppliersView } from './views/SuppliersView';
import { HumidityView } from './views/HumidityView';

export function App() {
  const [activeTab, setActiveTab] = useState<TabId>('brief');
  const [brief, setBrief] = useState<BriefResponse | null>(null);
  const [error, setError] = useState<string | null>(null);
  const [kpiDrawerOpen, setKpiDrawerOpen] = useState(false);
  const [pdfModalOpen, setPdfModalOpen] = useState(false);
  const [pickBasketId, setPickBasketId] = useState<string | undefined>(undefined);

  const loadBrief = useCallback(async () => {
    try {
      const data = await getBrief('2026-12-11', 21);
      setBrief(data);
      setError(null);
    } catch (e) {
      setError(e instanceof Error ? e.message : 'Failed to load ShelfWatch backend');
    }
  }, []);

  useEffect(() => {
    loadBrief();
  }, [loadBrief]);

  function handleNavigate(tab: TabId, ctx?: { basketId?: string }) {
    if (ctx?.basketId) {
      setPickBasketId(ctx.basketId);
    }
    setActiveTab(tab);
  }

  return (
    <div className="min-h-screen bg-[#F6F4EF] text-[#16181D]">
      <TopNav
        activeTab={activeTab}
        onSelectTab={(t) => handleNavigate(t)}
        humidityPct={brief?.headline.currentHumidityPct}
        humidityRisk={brief?.headline.humidityRiskLevel}
      />

      <main className="mx-auto max-w-[1380px] px-6 py-8">
        {error && (
          <div className="mb-6 rounded-xl border border-[#C83219]/30 bg-[#FDF1EE] px-4 py-3 text-xs text-[#C83219]">
            Connection issue with SCO REST API: {error}
          </div>
        )}

        {!brief ? (
          <div className="rounded-xl border border-[#E5E0D5] bg-white p-12 text-center">
            <p className="font-display text-xl text-[#16181D]">Connecting to InterSystems SCO…</p>
            <p className="mt-1 font-mono-num text-xs text-[#5C616B]">
              Loading CrunchCo inventory, supplier telemetry, and Business KPIs
            </p>
          </div>
        ) : (
          <>
            {activeTab === 'brief' && (
              <MorningBriefView
                brief={brief}
                onNavigate={handleNavigate}
                onOpenKpiDrawer={() => setKpiDrawerOpen(true)}
                onOpenPdfModal={() => setPdfModalOpen(true)}
                onRefresh={loadBrief}
              />
            )}
            {activeTab === 'pick' && <PickDeskView initialBasketId={pickBasketId} />}
            {activeTab === 'suppliers' && (
              <SuppliersView
                onOpenBasket={(basketId) => handleNavigate('pick', { basketId })}
              />
            )}
            {activeTab === 'humidity' && <HumidityView onStatusChanged={loadBrief} />}
          </>
        )}
      </main>

      <ScoKpiDrawer
        open={kpiDrawerOpen}
        onClose={() => setKpiDrawerOpen(false)}
        kpis={brief?.scoKpis ?? []}
      />

      <PdfReportModal
        open={pdfModalOpen}
        onClose={() => setPdfModalOpen(false)}
      />
    </div>
  );
}

export default App;
