# ShelfWatch — 3-Minute Demo Video Storyboard

**Target length:** 2:45–3:00 (under the 5-minute contest limit)  
**Resolution:** `1440×900` browser recording of `http://localhost:52773/shelfwatch/` + IRIS Management Portal (`SC` namespace)  
**Core Narrative:** *"What Sam does at 7:00 AM on a Monday morning in December."*

---

### 0:00 – 0:25 | Scene 1: The Monday Morning Problem (`Morning Brief`)
- **Screen:** Open `http://localhost:52773/shelfwatch/` on **Morning Brief**.
- **Narration:**  
  "It's Monday morning, December 11th, at CrunchCo Distribution in Harrisburg. Sam manages holiday gift baskets across 17 data tables—late suppliers, expiring cookies, and damp winter air. Instead of opening five spreadsheets, Sam opens **ShelfWatch**, running directly on InterSystems Supply Chain Orchestrator 2026.1."
- **Action:** Point cursor across the 4 KPI cards: **56.7%** At-Risk Inventory, **343** Open Orders at Risk, **61.9% WATCH** Warehouse Humidity, and **$361,968** Gift Basket Revenue. Click **Inspect 5 Live SCO KPIs** briefly to show native `/api/SC/scbi/v1` cube backing, then close the drawer.

### 0:25 – 1:15 | Scene 2: Picking the Right Lot & Finding the Basket Bottleneck (`Pick Desk`)
- **Screen:** Click **Pick Desk** → select `PART004` (`Gingerbread Cookies`).
- **Narration:**  
  "First stop: the warehouse floor. Sam needs Gingerbread Cookies for today's gift baskets. ShelfWatch calls our Embedded Python FEFO API on `SC_Data.ProductInventory`—it skips 320 expired units and 160 units expiring within the 21-day shipping window, and prints one crisp pick ticket: `LOT-7C6C1FEC`, expiring January 4th."
- **Action:** Toggle `Gift Basket BOM` → click `PROD004` (`Gingerbread House Kit Basket`). Expand **IRIS REST API Inspector** briefly to show the live JSON endpoint.
- **Narration:**  
  "Switching to Gift Basket BOM view shows why assembly is capped: `PROD004` has 128 baskets of open demand, but **Candy Canes (`PART001`)** only have 70 shippable units left—limiting assembly to 70 baskets today."

### 1:15 – 1:55 | Scene 3: Late Suppliers & Exposed Spend (`Suppliers`)
- **Screen:** Click **Suppliers** → click `SUP-0005` (`Prairie Crunch Snacks`), then `SUP-0002` (`Golden Oven Bakery`).
- **Narration:**  
  "Why are cookies and snacks running tight? Our Supplier Scorecard—backed by SCO's native `SupplyShipmentCube` across 1,667 delivered shipments—ranks suppliers worst-first. Prairie Crunch Snacks is at **59.6%** on-time with 6 active delayed shipments; Golden Oven Bakery is at **63.7%** with $67,453 in open POs. Click any delayed shipment or impacted basket to trace straight back to the BOM."

### 1:55 – 2:45 | Scene 4: Winter Storm Humidity → Native SCO Issue Closure (`Humidity & Alerts`)
- **Screen:** Click **Humidity & Alerts**. Show the 48-hour Harrisburg baseline climbing to `61.9%`. Click **Simulate Winter Storm (78% RH)**.
- **Narration:**  
  "Now a winter front hits Harrisburg. When we ingest a 78% humidity reading—or poll live Open-Meteo telemetry—the message flows through `ShelfWatch.Interop.WeatherPollService` and `HumidityAlertProcess` inside `SC.Core.BP.SCDefaultProduction`. Instantly, the chart spikes past the 65% threshold, `WarehouseHumidityAlert` KPI jumps to 78, moisture-sensitive candy canes and cookies are flagged, and an open `SC.Data.Issue` is created."
- **Action:** Click **Resolve & Close in SCO** on the open `ISS-HUM-...` card. Briefly switch tab to the SCO Management Portal (`http://localhost:52773/csp/sys/%25CSP.Portal.Home.zen?$NAMESPACE=SC`) or show **Morning Brief** updated with closed issue, then click **Reset Baseline** before wrapping.

### 2:45 – 3:00 | Outro
- **Screen:** Return to `Morning Brief`.
- **Narration:**  
  "One `docker compose up`, 11 DeepSee Cubes, 5 native SCO Business KPIs, and an Interoperability alert loop built for Sam's Monday morning. Thanks for watching ShelfWatch."
