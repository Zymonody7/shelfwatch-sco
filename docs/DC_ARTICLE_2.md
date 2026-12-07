# Watch ShelfWatch in Action: 3 Minutes with Sam on a Monday Morning

*Tags: Supply Chain Orchestrator, InterSystems IRIS, Video Demo, Business Intelligence, Embedded Python*

---

In our [first architecture article](https://community.intersystems.com/post/shelfwatch-turning-crunchcos-supply-chain-data-monday-morning-control-tower-intersystems-sco), we showed how **ShelfWatch** wires 17 CrunchCo datasets, 11 DeepSee Cubes, 5 native SCO Business KPIs, Embedded Python FEFO/BOM planning, and an IRIS Interoperability weather alert pipeline into `containers.intersystems.com/intersystems/supplychainorchestrator-community:2026.1-1.7.3`.

In this companion walkthrough (see the **demo video** below), we put those pieces through Sam's exact Monday-morning routine on **December 11, 2026**:

**[Watch ShelfWatch Demo on YouTube (2m18s)](https://youtu.be/b1JrnXAI0sw)**

### What Happens in the Video

1. **0:00 — Morning Brief (`http://localhost:52773/shelfwatch/`)**:  
   Sam sees **56.7%** at-risk inventory, **343** open orders committed past requested delivery, **$361,968** total basket revenue, and **61.9% RH (WATCH)** in Harrisburg—plus the **Inspect 5 Live SCO KPIs** drawer pulling live values from `/api/SC/scbi/v1/kpi/values/*`.
2. **0:25 — Pick Desk (FEFO & Gift Basket BOM)**:  
   On `PART004` (*Gingerbread Cookies*), the floor picker skips 5 expired/short-dated lots with full audit trail visibility and pulls `LOT-7C6C1FEC`. Switching to **Gift Basket BOM** for `PROD004` immediately surfaces that **Candy Canes (`PART001`, 70 units)** cap today's assembly below the 128-basket open demand.
3. **1:15 — Supplier Scorecard**:  
   Sorted worst-first from `SupplyShipmentCube`, **Prairie Crunch Snacks (`SUP-0005`, 59.6% OTD)** and **Golden Oven Bakery (`SUP-0002`, 63.7% OTD)** stand out immediately with delayed in-transit GPS coordinates and open PO exposure.
4. **1:55 — Winter Storm Trigger → SCO Issue Closure**:  
   Clicking **Simulate Winter Storm (78% RH)** sends a telemetry message through `SC.Core.BP.SCDefaultProduction` (`WeatherPollService` → `HumidityAlertProcess`), spikes the timeline past the 65% threshold, updates `WarehouseHumidityAlert`, and opens a live `SC.Data.Issue`—which Sam mitigates and closes right from the screen.

### Run It Locally in One Command

```bash
git clone https://github.com/Zymonody7/shelfwatch-sco.git
cd shelfwatch-sco
docker compose up -d --build
```

Then open <http://localhost:52773/shelfwatch/> (or try the live Online Demo at <http://82.157.10.235:52773/shelfwatch/>).
