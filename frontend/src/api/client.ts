export type TabId = 'brief' | 'pick' | 'suppliers' | 'humidity';

export interface ScoKpiValue {
  label: string;
  value: number | null;
  details?: {
    rawValue?: number;
    baseValue?: number;
  };
}

export interface ScoKpi {
  name: string;
  label: string;
  description: string;
  cube: string;
  valueType: 'raw' | 'percentage' | string;
  measure: string;
  issueKpi: boolean;
  watchingThreshold?: number;
  warningThreshold?: number;
  values: ScoKpiValue[];
}

export interface PriorityAction {
  priority: number;
  severity: 'critical' | 'warning' | 'info';
  category: string;
  title: string;
  detail: string;
  targetView: 'brief' | 'fefo' | 'suppliers' | 'humidity';
}

export interface RevenueProductItem {
  uid: string;
  name: string;
  family: string;
  revenue: number;
  openDemandValue: number;
  maxPackableBaskets: number;
}

export interface InTransitShipment {
  uid: string;
  carrierId: string;
  status: string;
  shipDate: string;
  eta: string;
  requestedDate: string;
  committedDate: string;
  delayed: boolean;
  delayDays: number;
  transportMode: string;
  latestCoordinate: string;
}

export interface SupplierItem {
  uid: string;
  name: string;
  tier: string;
  status: string;
  onTimeCount: number;
  lateCount: number;
  deliveredTotal: number;
  onTimeRate: number;
  avgDaysLate: number;
  inTransitCount: number;
  delayedInTransitCount: number;
  suppliedParts: { uid: string; name: string }[];
  impactedBaskets: { uid: string; name: string }[];
  exposedOpenRevenue: number;
  inTransitShipments: InTransitShipment[];
}

export interface IssueItem {
  uid: string;
  description: string;
  issueCategory: string;
  issueRegion: string;
  triggerType: string;
  triggerObjectId: string;
  impactedObjectType: string;
  impactedObjectId: string;
  severity: number;
  urgency: number;
  status: 'open' | 'closed' | string;
  source: string;
  createdAt: string;
  closedAt: string;
  resolutionUser: string;
  resolutionType: string;
  resolutionNote: string;
  issueData: string;
}

export interface BriefResponse {
  snapshotDate: string;
  minShelfLifeDays: number;
  headline: {
    totalInventoryQty: number;
    shippableQty: number;
    expiringSoonQty: number;
    expiredQty: number;
    atRiskInventoryPct: number;
    openSalesOrders: number;
    lateOpenSalesOrders: number;
    lateOpenOrdersValue: number;
    totalBasketRevenue: number;
    currentHumidityPct: number;
    humidityRiskLevel: 'NORMAL' | 'WATCH' | 'WARNING' | string;
    openIssuesCount: number;
  };
  priorityActions: PriorityAction[];
  revenueByProduct: RevenueProductItem[];
  supplierRankings: SupplierItem[];
  lateOpenOrders: {
    uid: string;
    customerId: string;
    customerName: string;
    orderValue: number;
    requestedDeliveryDate: string;
    committedDeliveryDate: string;
  }[];
  openIssues: IssueItem[];
  scoKpis: ScoKpi[];
}

export interface LotDetail {
  uid: string;
  lotNumber: string;
  locationId: string;
  quantity: number;
  uom: string;
  expirationDate: string;
  daysRemaining: number | null;
  effectiveDaysRemaining: number | null;
  humidityPenaltyDays: number;
  selectedReason?: string;
  skipReason?: string;
  skipDetail?: string;
}

export interface NextLotResponse {
  product: {
    uid: string;
    name: string;
    type: string;
    category: string;
    family: string;
    moistureSensitive: boolean;
    moistureFactor: string;
    moistureNote: string;
  };
  asOf: string;
  minDays: number;
  cutoffDate: string;
  warehouseHumidity: {
    humidityPct: number;
    riskLevel: string;
    humidityPenaltyDays: number;
  };
  selectedLot: LotDetail | null;
  otherGoodLots: LotDetail[];
  skippedLots: LotDetail[];
  summary: {
    totalQty: number;
    shippableQty: number;
    expiringSoonQty: number;
    expiredQty: number;
  };
}

export interface CatalogResponse {
  parts: {
    uid: string;
    name: string;
    category: string;
    family: string;
    moistureSensitive: boolean;
    summary: {
      totalQty: number;
      shippableQty: number;
      expiringSoonQty: number;
      expiredQty: number;
    };
    selectedLot: LotDetail | null;
    skippedCount: number;
  }[];
  baskets: {
    uid: string;
    name: string;
    category: string;
    family: string;
    maxPackableBaskets: number;
    bottleneck: {
      itemId: string;
      name: string;
      supportedBaskets: number;
      shippableQty: number;
      requiredPerBasket: number;
    } | null;
    openDemandQty: number;
    openDemandValue: number;
    totalRevenue: number;
  }[];
}

export interface BasketPlanResponse {
  basket: {
    uid: string;
    name: string;
    category: string;
    family: string;
  };
  asOf: string;
  minDays: number;
  maxPackableBaskets: number;
  bottleneck: {
    itemId: string;
    name: string;
    supportedBaskets: number;
    shippableQty: number;
    requiredPerBasket: number;
  } | null;
  openDemandQty: number;
  openDemandValue: number;
  components: {
    bomId: string;
    itemId: string;
    name: string;
    category: string;
    moistureSensitive: boolean;
    requiredPerBasket: number;
    uom: string;
    shippableQty: number;
    expiringSoonQty: number;
    expiredQty: number;
    basketsSupported: number;
    selectedLot: LotDetail | null;
    inboundShipments: {
      supplierId: string;
      supplierName: string;
      eta: string;
      requested: string;
      delayed: boolean;
      qty: number;
    }[];
  }[];
  openOrders: {
    orderId: string;
    customerId: string;
    customerName: string;
    requestedDeliveryDate: string;
    committedDeliveryDate: string;
    isLate: boolean;
    quantity: number;
    value: number;
  }[];
}

export interface WeatherReading {
  uid: string;
  locationId: string;
  recordedAt: string;
  temperatureC: number;
  humidityPct: number;
  dewPointC: number;
  riskLevel: 'NORMAL' | 'WATCH' | 'WARNING' | string;
  source: string;
}

export interface HumidityResponse {
  location: {
    uid: string;
    name: string;
    city: string;
    coordinates: string;
    watchThresholdPct: number;
    warningThresholdPct: number;
  };
  latest: WeatherReading | null;
  series: WeatherReading[];
  exposedParts: {
    productId: string;
    name: string;
    category: string;
    sensitivity: string;
    reason: string;
    onHandQty: number;
  }[];
  humidityIssues: IssueItem[];
}

const API_BASE = '/api/shelfwatch/v1';

async function fetchJson<T>(url: string, init?: RequestInit): Promise<T> {
  const res = await fetch(url, {
    headers: { Accept: 'application/json', ...(init?.headers ?? {}) },
    ...init,
  });
  if (!res.ok) {
    const text = await res.text();
    throw new Error(`HTTP ${res.status}: ${text}`);
  }
  return res.json() as Promise<T>;
}

export function getBrief(asOf = '2026-12-11', minDays = 21) {
  return fetchJson<BriefResponse>(`${API_BASE}/brief?asOf=${encodeURIComponent(asOf)}&minDays=${minDays}`);
}

export function getCatalog(asOf = '2026-12-11', minDays = 21) {
  return fetchJson<CatalogResponse>(`${API_BASE}/lots/catalog?asOf=${encodeURIComponent(asOf)}&minDays=${minDays}`);
}

export function getNextLot(productId: string, asOf = '2026-12-11', minDays = 21) {
  return fetchJson<NextLotResponse>(
    `${API_BASE}/lots/next/${encodeURIComponent(productId)}?asOf=${encodeURIComponent(asOf)}&minDays=${minDays}`,
  );
}

export function getBasketPlan(productId: string, asOf = '2026-12-11', minDays = 21) {
  return fetchJson<BasketPlanResponse>(
    `${API_BASE}/lots/basket/${encodeURIComponent(productId)}?asOf=${encodeURIComponent(asOf)}&minDays=${minDays}`,
  );
}

export function getSuppliers() {
  return fetchJson<{ suppliers: SupplierItem[] }>(`${API_BASE}/suppliers`);
}

export function getHumidity() {
  return fetchJson<HumidityResponse>(`${API_BASE}/humidity`);
}

export function ingestHumidity(mode: 'live' | 'storm' | 'reset', humidityPct = 78) {
  return fetchJson<Record<string, unknown>>(`${API_BASE}/humidity/ingest`, {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify({ mode, humidityPct }),
  });
}

export function getIssues() {
  return fetchJson<{ issues: IssueItem[] }>(`${API_BASE}/issues`);
}

export function resolveIssue(uid: string, note: string, resolutionType = 'manual') {
  return fetchJson<{ uid: string; status: string; closedAt: string }>(
    `${API_BASE}/issues/${encodeURIComponent(uid)}/resolve`,
    {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ note, resolutionType }),
    },
  );
}

export function getKpis() {
  return fetchJson<{ kpis: ScoKpi[] }>(`${API_BASE}/kpis`);
}

export async function exportPdfReport(
  title: string,
  widgets: string[],
  asOf = '2026-12-11',
  minDays = 21,
): Promise<Blob> {
  const res = await fetch(`${API_BASE}/reports/pdf`, {
    method: 'POST',
    headers: { 'Content-Type': 'application/json', Accept: 'application/pdf' },
    body: JSON.stringify({ title, widgets, asOf, minDays }),
  });
  if (!res.ok) {
    throw new Error(`PDF export failed (HTTP ${res.status})`);
  }
  return res.blob();
}

export function formatCurrency(v: number) {
  return new Intl.NumberFormat('en-US', {
    style: 'currency',
    currency: 'USD',
    maximumFractionDigits: v >= 1000 ? 0 : 2,
  }).format(v);
}

export function formatNumber(v: number) {
  return new Intl.NumberFormat('en-US').format(Math.round(v));
}
