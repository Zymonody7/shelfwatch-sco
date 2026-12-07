# ShelfWatch: Turning CrunchCo's Supply Chain Data into a Monday Morning Control Tower on InterSystems SCO

*Tags: Supply Chain Orchestrator, InterSystems IRIS, Embedded Python, Interoperability, Business Intelligence*

---

When Sam, warehouse manager at **CrunchCo Distribution**, walks in on a Monday morning in December, the data is already there—17 tables of purchase orders, inbound shipments, lot expirations, gift-basket BOMs, and customer orders. The hard part is turning those raw rows into three immediate answers before 9:00 AM:

1. **Which lot should the floor pick first (FEFO) without shipping stale or expired stock?**
2. **Which late suppliers are quietly starving our highest-revenue holiday gift baskets?**
3. **Will damp winter air in Harrisburg ruin candy canes and cookies before anyone notices?**

**ShelfWatch** answers all three natively on **InterSystems Supply Chain Orchestrator (SCO) Community Edition `2026.1-1.7.3`**, combining SCO's Data Model, DeepSee Cubes, Business KPIs, Interoperability Productions, and Embedded Python.

---

## 1. Loading the CrunchCo Dataset into Native `SC_Data.*` Tables

Rather than inventing parallel tables outside SCO, `ShelfWatch.Loader` loads all 17 CrunchCo CSVs directly into `SC_Data.*` (`Location`, `Carrier`, `Product`, `Supplier`, `Customer`, `BOM`, `ProductInventory`, `InventoryThreshold`, `DemandPlan`, `PurchaseOrder`, `PurchaseOrderLine`, `SupplyShipment`, `SupplyShipmentLine`, `SalesOrder`, `SalesOrderLine`, `SalesShipment`, `SalesShipmentLine`) in foreign-key parent-first order using Embedded Python staging + IRIS `LOAD DATA FROM FILE`.

During loading, we normalize CrunchCo-specific quirks cleanly:
- `BOM.csv` boolean strings (`YES`/`NO`) are coerced to `1`/`0` for `SC_Data.BOM.isAlternate`.
- `locations.csv` `"lat, lon"` coordinates split into `latitude` and `longitude`.
- `productInventory.csv` rows receive deterministic human-readable lot codes (`LOT-<uid[:8]>`) alongside their primary `uid`.

We also extend the SCO Data Model natively via `POST /api/SC/scmodel/v1/objects` to add **`WeatherReading`** (`SC.Data.WeatherReading`), populated with 48 hourly Harrisburg, PA (`40.264070, -76.795410`) temperature, humidity, and dew-point readings leading into the Dec 11 snapshot.

---

## 2. Three Custom Cubes + Five Native SCO Business KPIs

SCO `2026.1-1.7.3` ships 8 built-in DeepSee cubes (`SupplyShipmentCube`, `ProductInventoryCube`, `SalesOrderCube`, `SalesOrderLineCube`, `IssueCube`, etc.). To match CrunchCo's exact snapshot date (`2026-12-11`) and per-basket revenue breakdown, ShelfWatch adds 3 custom cubes:

- **`ShelfWatchInventoryCube`** (`SC.Data.ProductInventory`): classifies every lot against `2026-12-11` (`OutOfStock`, `Expired`, `Expiring3Weeks`, `Good`) using `$ZDATEH` integer date math.
- **`ShelfWatchRevenueCube`** (`SC.Data.SalesOrderLine`): aggregates `totalRevenue` by `productName` across all 8 gift baskets (`$361,968.39` total, led by *Winter Wonderland Grand Basket* at `$79,641.15`).
- **`ShelfWatchHumidityCube`** (`SC.Data.WeatherReading`): tracks `maxHumidity` and `avgHumidity` by warehouse location and telemetry source.

Across these 11 cubes, `ShelfWatch.Setup` registers **5 live SCO Business KPIs** via `/api/SC/scbi/v1/kpi/definitions`:

| KPI Name | Cube | Result on CrunchCo Snapshot |
|---|---|---|
| `SupplierOnTimeDelivery` | `SupplyShipmentCube` | `83%` overall; **Prairie Crunch Snacks 60%**, **Golden Oven Bakery 64%** |
| `ExpiringInventoryPct` | `ShelfWatchInventoryCube` | **57%** (`69,660 / 122,783` units expired or within 21 days) |
| `LateOpenSalesOrders` | `SalesOrderCube` | **70** late open orders (by shipment SLA) / **343** committed past requested date |
| `TotalRevenueByProduct` | `ShelfWatchRevenueCube` | Exact breakdown across all 8 gift baskets |
| `WarehouseHumidityAlert` | `ShelfWatchHumidityCube` | `61.9% RH` baseline (`WATCH` threshold 60%, `WARNING` 65%, issue-enabled) |

---

## 3. Embedded Python FEFO + BOM Readiness & Interoperability Weather Alerts

Two operational workflows tie the analytics together:

- **Next-Expiring Lot & BOM Packability (`ShelfWatch.Analytics.Planner`):**  
  `GET /api/shelfwatch/v1/lots/next/PART004?asOf=2026-12-11&minDays=21` walks every lot in expiration order, explicitly recording why `320` expired units and `160` `<21d` units are skipped before selecting `LOT-7C6C1FEC` (`2027-01-04`, `93` units). Expanding `SC_Data.BOM` via `/lots/basket/PROD004` immediately reveals that **Candy Canes (`PART001`, 70 units)**—not cookies—is the limiting component capping `PROD004` at 70 baskets.
- **Weather Ingestion → SCO Issue Lifecycle (`WeatherPollService` → `HumidityAlertProcess`):**  
  Registered directly inside `SC.Core.BP.SCDefaultProduction`, `WeatherPollService` polls live Open-Meteo data for Harrisburg (or simulates a `78% RH` winter storm) and routes a typed `WeatherReadingMsg` to `HumidityAlertProcess`, which persists the reading, refreshes `ShelfWatchHumidityCube`, and opens a native `SC.Data.Issue` (`HumidityRisk`) that Sam can resolve and close directly from the dashboard.

---

## 4. Implementing Community Idea `DPI-I-282` (PDF Reports for IRIS BI)

Warehouse managers rarely forward a browser URL to finance or regional ops—they attach a crisp PDF summary to Monday's dispatch email. ShelfWatch implements [**DPI-I-282 — PDF reports for IRIS BI**](https://ideas.intersystems.com/ideas/DPI-I-282):
- On the frontend (`PdfReportModal.tsx`), Sam can title the report, toggle any of the 6 IRIS BI / SCO widgets, and reorder them with Up/Down controls.
- On the backend (`ShelfWatch.Analytics.PdfReport` + `POST /api/shelfwatch/v1/reports/pdf`), Embedded Python renders a multi-page PDF 1.4 document with live SCO KPIs, vector revenue/SLA bar charts, open `SC.Data.Issue` rows, and FEFO bottlenecks—with zero external PDF binary dependencies.

---

## 5. Lessons Learned Building on SCO CE `2026.1-1.7.3`

Along the way we verified several practical guardrails on the Community Edition image and filed two verified non-duplicate bug reports ([Issue #40](https://github.com/intersystems-community/sco-bug-reports/issues/40) and [Issue #41](https://github.com/intersystems-community/sco-bug-reports/issues/41), reproduced in [`docs/BUG_REPORTS.md`](https://github.com/Zymonody7/shelfwatch-sco/blob/main/docs/BUG_REPORTS.md)):
1. Enable `DeepSeeEnabled = 1` on `/csp/sc` and clear `ChangePassword = 0` on `SuperUser` during automated container bootstrap.
2. When creating custom SCO objects via `/scmodel/v1/objects`, pass `"required": 0|1`, keep descriptions alphanumeric, and trigger `POST /updatecustomapi`—and note that custom objects omit `Parameter DSTIME = "AUTO"`, so call `%BuildCube` after ingesting custom rows.
3. On `SC.Data.Issue`, keep `description <= 128` chars and match `VALUELIST` constraints (`triggerType` in `{KPI, externalEvent, BPL, API}`; `resolutionType` in `{manual, bpl, noLongerValid}`).

- **GitHub Repository:** [Zymonody7/shelfwatch-sco](https://github.com/Zymonody7/shelfwatch-sco)
- **Live Online Demo:** <http://82.157.10.235:52773/shelfwatch/>
- **3-Minute Demo Video:** <https://youtu.be/b1JrnXAI0sw>

Try it locally in one command with `docker compose up -d --build`, then open `http://localhost:52773/shelfwatch/`.
