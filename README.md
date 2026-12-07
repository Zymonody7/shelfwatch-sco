# ShelfWatch — Monday Morning Warehouse Command for InterSystems SCO

**TL;DR:** ShelfWatch turns CrunchCo's raw purchase orders, supply shipments, lot expirations, gift-basket BOMs, and Harrisburg warehouse weather telemetry into a single Monday-morning decision desk built natively on **InterSystems Supply Chain Orchestrator (SCO) `2026.1-1.7.3`**. It delivers all four Holiday Rush tasks—Supplier Performance KPIs, a Next-Expiring Lot (FEFO) & BOM Readiness REST API, an IRIS Interoperability humidity alert pipeline connected to Open-Meteo & `SC.Data.Issue`, and an executive Warm Swiss Editorial dashboard backed by 11 DeepSee Cubes and 5 live SCO Business KPIs.

---

## Live Views

### 1. Morning Brief & IRIS BI PDF Report Builder (Idea `DPI-I-282`)
![ShelfWatch Morning Brief](docs/screenshots/01-morning-brief.png)
![ShelfWatch PDF Report Builder](docs/screenshots/06-pdf-report-builder.png)

### 2. Pick Desk — *Next-Expiring Lot (FEFO) with Full Skip Audit & Gift Basket BOM Limits*
![ShelfWatch FEFO Pick Desk](docs/screenshots/02-pick-desk-fefo.png)
![ShelfWatch Gift Basket BOM](docs/screenshots/03-pick-desk-bom.png)

### 3. Supplier Scorecard — *On-Time Delivery KPI & In-Transit Delay Impact*
![ShelfWatch Suppliers Scorecard](docs/screenshots/04-suppliers.png)

### 4. Humidity & Alerts — *Interoperability Weather Ingestion → SCO Issue Lifecycle*
![ShelfWatch Humidity Storm Alert](docs/screenshots/05-humidity-storm.png)

---

## Quick Start (One Command)

Requires Docker Desktop (supports both `linux/amd64` and `linux/arm64` Apple Silicon).

```bash
git clone https://github.com/Zymonody7/shelfwatch-sco.git
cd shelfwatch-sco
docker compose up -d --build
```

Startup automatically configures IRIS namespace `SC`, registers the custom `WeatherReading` SCO Data Model object, loads all 17 CrunchCo CSVs plus the 48-hour Harrisburg weather dataset, compiles and builds 11 DeepSee Cubes, registers 5 native SCO Business KPIs, wires the Interoperability weather service into `SC.Core.BP.SCDefaultProduction`, and serves the React dashboard on WebGateway port `52773`.

- **Live Public Demo:** <http://82.157.10.235:52773/shelfwatch/> *(no login required)*
- **ShelfWatch Local App:** <http://localhost:52773/shelfwatch/> *(no login required)*
- **SCO Management Portal (`SC` namespace):** <http://localhost:52773/csp/sys/%25CSP.Portal.Home.zen?$NAMESPACE=SC> (`SuperUser` / `SYS`)
- **SCO DeepSee / BI Portal:** enabled on `/csp/sc` (`DeepSeeEnabled=1`)

> On a first cold start, building the 8 built-in SCO DeepSee Cubes across 17k+ records takes ~3–4 minutes; subsequent container restarts skip the already-populated built-in cubes and complete in seconds.

To verify everything end to end after startup:

```bash
python3 scripts/verify_backend.py
```

---

## How ShelfWatch Solves All 4 Holiday Rush Tasks

| Contest Task | SCO Native Foundation | What Sam Gets |
|---|---|---|
| **1. Supplier Performance KPI** | `SupplyShipmentCube` + SCO Business KPI `SupplierOnTimeDelivery` (`/api/SC/scbi/v1`) | Instant SLA ranking across 1,667 delivered shipments (`SUP-0005` Prairie Crunch Snacks at **59.6%**, `SUP-0002` Golden Oven Bakery at **63.7%**), plus in-transit delayed loads, GPS coordinates, and Open PO spend exposure. |
| **2. Next-Expiring Lot API** | `SC_Data.ProductInventory` + `ShelfWatchInventoryCube` + Embedded Python REST API | `GET /api/shelfwatch/v1/lots/next/:productId` returns the earliest valid FEFO lot while explicitly auditing skipped `OUT_OF_STOCK`, `EXPIRED`, and `<21d` lots—plus a **Gift Basket BOM** view revealing `PART001` (Candy Canes, 70 units) caps `PROD004` & `PROD007` assembly. |
| **3. Humidity Alerts** | Custom SCO model `WeatherReading` + `WeatherPollService` / `HumidityAlertProcess` + `WarehouseHumidityAlert` KPI + `SC.Data.Issue` | Polls live Harrisburg, PA weather (`40.264070, -76.795410`) via Open-Meteo or triggers a **Simulate Winter Storm (78% RH)** spike inside IRIS Interoperability, raising a native `SC.Data.Issue` that can be closed right from the UI. |
| **4. Warehouse Dashboard** | 5 live SCO Business KPIs (`ExpiringInventoryPct`, `LateOpenSalesOrders`, `TotalRevenueByProduct`, `SupplierOnTimeDelivery`, `WarehouseHumidityAlert`) + React + Recharts | Single-screen Morning Brief showing **56.7%** at-risk inventory, **343** open orders committed past requested delivery, **$361,968** revenue across 8 baskets (`Winter Wonderland` #1 at **$79,641**), and prioritized pre-9:00 AM actions. |

---

## Architecture

```mermaid
flowchart LR
    CSV["17 CrunchCo CSVs + weather_history.csv"] --> Loader["ShelfWatch.Loader (Embedded Python LOAD DATA)"]
    OpenMeteo["Open-Meteo Live Weather / Storm Trigger"] --> BS["WeatherPollService (Ens.BusinessService)"]
    BS --> BP["HumidityAlertProcess (Ens.BusinessProcess)"]
    Loader --> SCData["SC_Data.* + Custom SC.Data.WeatherReading"]
    BP --> SCData
    BP --> Issues["SC.Data.Issue (Native SCO Issues)"]
    SCData --> Cubes["8 Built-in SCO Cubes + 3 ShelfWatch Cubes"]
    Cubes --> KPIs["5 Native SCO Business KPIs (/api/SC/scbi/v1)"]
    SCData --> Planner["ShelfWatch.Analytics.Planner (Embedded Python FEFO & BOM)"]
    KPIs --> Planner
    Planner --> REST["/api/shelfwatch/v1/* (ShelfWatch.API.Dispatch)"]
    REST --> UI["WebGateway :52773/shelfwatch/ (React + Recharts)"]
```

---

## Custom Dataset & Weather Generator

In addition to the 17 official CrunchCo CSVs (`data/crunchco/`), ShelfWatch ships a 48-hour Harrisburg warehouse telemetry dataset (`data/weather_history.csv`) generated by `scripts/generate_weather_dataset.py`:

```bash
python3 scripts/generate_weather_dataset.py --scenario baseline --check
```

Supported trajectories: `baseline` (climbs from 44.0% to 61.9% RH into Dec 11), `storm` (breaches 65% threshold), and `cold-snap`.

---

## REST API & SCO KPI Verification

Every endpoint is backed live by InterSystems IRIS (`SC` namespace):

- `GET /api/shelfwatch/v1/health` — table row counts across `SC_Data.*`
- `GET /api/shelfwatch/v1/brief?asOf=2026-12-11&minDays=21` — Morning Brief payload
- `GET /api/shelfwatch/v1/lots/catalog` — all 16 parts & 8 gift baskets
- `GET /api/shelfwatch/v1/lots/next/PART004?asOf=2026-12-11&minDays=21` — Next-Expiring Lot (FEFO) with full skipped-lot audit
- `GET /api/shelfwatch/v1/lots/basket/PROD004?asOf=2026-12-11&minDays=21` — Gift Basket BOM packability & bottleneck
- `GET /api/shelfwatch/v1/suppliers` — 6-supplier OTD scorecard & delayed in-transit shipments
- `GET /api/shelfwatch/v1/humidity` — Harrisburg telemetry timeline & moisture-sensitive parts
- `POST /api/shelfwatch/v1/humidity/ingest` — `{"mode":"storm","humidityPct":78}` | `{"mode":"live"}` | `{"mode":"reset"}`
- `GET /api/shelfwatch/v1/issues` & `POST /api/shelfwatch/v1/issues/:uid/resolve`
- `POST /api/shelfwatch/v1/reports/pdf` — builds and streams a printable multi-page IRIS BI PDF report for any ordered widget subset (`DPI-I-282`)
- `GET /api/shelfwatch/v1/kpis` — live definitions & values pulled from `/api/SC/scbi/v1`

Quick `curl` test:

```bash
# Next valid FEFO lot for Gingerbread Cookies (skips 320 expired + 160 within 21d)
curl -s "http://localhost:52773/api/shelfwatch/v1/lots/next/PART004?asOf=2026-12-11&minDays=21" | python3 -m json.tool

# Native SCO Business KPI value
curl -s -u SuperUser:SYS "http://localhost:52773/api/SC/scbi/v1/kpi/values/SupplierOnTimeDelivery?expandDimension=supplier"
```

---

## Bonus Table

| Bonus Category | Max Pts | Status | Evidence / Link |
|---|---:|---|---|
| **Build Your Own Dataset** | 3 | Implemented | 48-hour Harrisburg warehouse telemetry (`data/weather_history.csv`) + generator [`scripts/generate_weather_dataset.py`](scripts/generate_weather_dataset.py) + custom SCO `WeatherReading` object |
| **Business Intelligence Visualization** | 3 | Implemented | 8 built-in + 3 custom DeepSee Cubes (`ShelfWatchInventoryCube`, `ShelfWatchRevenueCube`, `ShelfWatchHumidityCube`), 5 native SCO Business KPIs, and `/csp/sc` BI enabled |
| **Embedded Python** | 3 | Implemented | `[ Language = python ]` across [`Loader.cls`](src/ShelfWatch/Loader.cls), [`Planner.cls`](src/ShelfWatch/Analytics/Planner.cls), [`WeatherPollService.cls`](src/ShelfWatch/Interop/WeatherPollService.cls), [`HumidityAlertProcess.cls`](src/ShelfWatch/Interop/HumidityAlertProcess.cls), and [`Setup.cls`](src/ShelfWatch/Setup.cls) |
| **Docker Container Usage** | 2 | Implemented | Multi-stage [`Dockerfile.webgateway`](Dockerfile.webgateway), [`Dockerfile`](Dockerfile) extending `supplychainorchestrator-community:2026.1-1.7.3`, and zero-touch [`docker-compose.yml`](docker-compose.yml) |
| **IPM Package Deployment** | 2 | Manifest included | [`module.xml`](module.xml) (`shelfwatch` 1.0.0 ZPM package); note SCO CE `2026.1-1.7.3` ships without IPM pre-installed (`sco-bug-reports#33`) |
| **Find a Bug in SCO** | 3 | Filed (2 verified bugs) | Issue [#40](https://github.com/intersystems-community/sco-bug-reports/issues/40) (`DSTIME=AUTO` omitted on custom objects) & Issue [#41](https://github.com/intersystems-community/sco-bug-reports/issues/41) (`irispython` `ModuleNotFoundError` on `arm64`) — full repro in [`docs/BUG_REPORTS.md`](docs/BUG_REPORTS.md) |
| **Online Demo** | 2 | **Live** | Public interactive dashboard: [**http://82.157.10.235:52773/shelfwatch/**](http://82.157.10.235:52773/shelfwatch/) |
| **Implement an InterSystems Community Idea** | 4 | **Implemented** | Implements [**DPI-I-282: PDF reports for IRIS BI**](https://ideas.intersystems.com/ideas/DPI-I-282) (`Community Opportunity`) — interactive widget organizer & pure-Python PDF 1.4 report generator ([`PdfReport.cls`](src/ShelfWatch/Analytics/PdfReport.cls), [`PdfReportModal.tsx`](frontend/src/components/PdfReportModal.tsx), `POST /api/shelfwatch/v1/reports/pdf`) |
| **Video Demo** | 3 | **Published** | Narrated 2m18s demo uploaded to YouTube: [**Watch on YouTube**](https://youtu.be/b1JrnXAI0sw) ([`docs/DEMO_VIDEO_SCRIPT.md`](docs/DEMO_VIDEO_SCRIPT.md)) |
| **First Article on Developer Community** | 2 | **Published** | [**Architecture Article on Developer Community**](https://community.intersystems.com/post/shelfwatch-turning-crunchcos-supply-chain-data-monday-morning-control-tower-intersystems-sco) ([`docs/DC_ARTICLE_1.md`](docs/DC_ARTICLE_1.md)) |
| **Second Article on Developer Community** | 1 | **Published** | [**Video Walkthrough Article on Developer Community**](https://community.intersystems.com/post/watch-shelfwatch-action-2-minutes-sam-monday-morning) ([`docs/DC_ARTICLE_2.md`](docs/DC_ARTICLE_2.md)) |
| **Complete the Survey** | 1 | Survey open / ready to submit | [Contest Participant Questionnaire](https://forms.cloud.microsoft/r/AGuRKF5Jpn) (submitted via Open Exchange listing: [ShelfWatch on Open Exchange](https://openexchange.intersystems.com/package/ShelfWatch-%E2%80%94-Holiday-Rush-Warehouse-Command)) |

---

## License

[MIT](LICENSE)
