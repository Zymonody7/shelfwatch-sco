# SCO 2026.1-1.7.3 Live Environment Audit

Audit date: 2026-12-07  
Workspace: `/Users/a0000/projects/competition/shelfwatch-sco`

## 1. Runtime & Container Stack

- **Host architecture:** `arm64` (`aarch64` Docker engine `29.5.2`)
- **SCO Container:** `containers.intersystems.com/intersystems/supplychainorchestrator-community:2026.1-1.7.3` (multi-arch manifest includes `linux/amd64` and `linux/arm64`)
- **WebGateway Container:** `containers.intersystems.com/intersystems/webgateway:2026.1` (mapped `52773:80`)
- **IRIS Core Version:** `2026.1.0.234.1com`
- **SCO Package Versions (`/api/SC/scdata/v1/package-versions`):**
  - `isc-supply-chain`: `1.7.3`
  - `isc-supply-chain-ai-assistant`: `1.0.1-202609212145`
- **Namespace:** `SC` (running `SC.Core.BP.SCDefaultProduction` automatically on startup)

## 2. Authentication & Web Applications

- **First-boot credential behavior:** On a clean volume, `SuperUser`, `_SYSTEM`, and `Admin` exist with `ChangePassword=1` (`PasswordNeverExpires=0`). Basic Auth REST calls return `401` until `ChangePassword` is cleared (or password updated via SMP / `%SYS` `Security.Users.Modify`). After setting `ChangePassword=0, PasswordNeverExpires=1` with password `SYS`, Basic Auth (`SuperUser:SYS`) returns HTTP `200` on `/api/SC/*`.
- **Mounted Web Applications in `SC` (`Security.Applications`):**

| Path | Dispatch Class | Enabled | `DeepSeeEnabled` |
|---|---|---|---|
| `/api/SC/scmodel/v1` | `scmodelAPI.disp` | `1` | `0` |
| `/api/SC/scdata/v1` | `datamodelAPI.disp` | `1` | `0` |
| `/api/SC/scbi/v1` | `scbiAPI.disp` | `1` | `0` |
| `/api/SC/scai/v1` | `scaiAPI.disp` | `1` | `0` |
| `/api/SC/sccs/v1` | `sccloudserviceAPI.disp` | `1` | `0` |
| `/api/SC/scsam/v1` | `SC.Core.Analytics.SAM.samAPI.disp` | `1` | `0` |
| `/csp/sc` | *(CSP static/app)* | `1` | `0` *(causes 403 on IRIS BI pages unless enabled)* |

## 3. Built-in SCO Data Model (`SC.Data.*`, 33 Objects)

Verified via `GET /api/SC/scmodel/v1/objects` and `INFORMATION_SCHEMA.TABLES WHERE TABLE_SCHEMA='SC_Data'`:

- Master/Reference: `Product`, `BOM`, `Location`, `Supplier`, `ProductSupplier`, `Customer`, `Carrier`, `SLA`, `ServiceSLA`, `LeadtimeVariant`, `ProductionCapacity`, `TrackingService`
- Inventory/Demand: `ProductInventory`, `InventoryThreshold`, `DemandPlan`, `SupplyPlan`
- Orders/Shipments: `PurchaseOrder`, `PurchaseOrderLine`, `SupplyShipment`, `SupplyShipmentLine`, `SalesOrder`, `SalesOrderLine`, `SalesShipment`, `SalesShipmentLine`, `MfgOrder`, `RouteLeg`, `ShippingCost`, `ShipmentStop`, `ShipmentMilestone`, `ShipmentTracking`, `Milestone`
- Issues/Exceptions: `Issue`, `SCException`

Key observed column differences vs CrunchCo CSV headers (`data/crunchco/`):
- `ProductInventory` table columns (`SC_Data.ProductInventory`): `uid` (required), `siteLocationId` (required), `productId` (required), `quantity`, `quantityUom`, `expirationDate`, `lotNumber`, `locationNumber`, `status`, `inventoryType`, `inventoryClass`, `inventoryValue`, `valueCurrency`, `quantityReserved`.
  - CrunchCo `productInventory.csv` columns: `id,LocationId,ProductId,Quantity,UoM,ExpirationDate` (note: `lotNumber` is blank/absent in CSV, `id` maps to `uid`, `LocationId` maps to `siteLocationId`, `UoM` maps to `quantityUom`).
- `SupplyShipment`: `uid`, `supplierId`, `status`, `carrierId`, `originLocationId`, `destinationLocationId`, `actualShipDate`, `estimatedTimeOfArrival`, `deliveredDateTime`, `requestedTimeOfArrival`, `committedTimeOfArrival`, `transportMode`, `latestCoordinate`.
- `SalesOrder`: `uid`, `customerId`, `orderStatus`, `salesRegion`, `orderPlacedDate`, `shipToLocationId`, `orderValue`, `orderCurrency`, `requestedShipDate`, `requestedDeliveryDate`, `committedShipDate`, `committedDeliveryDate`.
- `BOM`: `uid`, `productId`, `itemId`, `parentItemId`, `quantity`, `unitOfMeasure`, `isAlternate`, `substituteFor`.
- `Issue`: `uid`, `description`, `issueCategory`, `issueRegion`, `triggerType`, `triggerObjectId`, `impactedObjectType`, `impactedObjectId`, `issueData`, `processName`, `source`, `severity`, `urgency`, `status`, `closeTime`, `resolutionUser`, `resolutionType`, `resolutionNote`.

## 4. Built-in DeepSee Cubes & Business KPIs

- **Pre-installed Business KPI definitions (`/api/SC/scbi/v1/kpi/definitions`):** `0` (`{"Status":"Success","Message":"No KPI definition found"}`).
- **8 Built-in DeepSee Cubes in `SC` (`%DeepSee.Utils.%GetCubeList`):**
  - `SupplyShipmentCube` (`SC.Data.SupplyShipment`): dims include `supplier`, `status`, `actualVsCommittedDelivery`, `actualVsRequestedDelivery` (`Early` / `OnTime` / `Late` via `SC.Core.Util.CubeUtil`).
  - `ProductInventoryCube` (`SC.Data.ProductInventory`): measures `totalQuantity`, `reservedQuantity`, `availableQuantity`, `totalValue`; dims include `productCategory`, `productFamily`, `expirationDateHierarchy`, `expirationStatus`, `siteLocationHierarchy`, `inventoryStatus`.
  - `SalesOrderCube` (`SC.Data.SalesOrder`): measures `totalOrderValue`, `averageOrderValue`, `maxOrderValue`; dims include `orderStatus`, `customer`, `orderPlacedDate`, `latestShipVsCommitted`, `latestDeliveryVsCommitted`, `latestDeliveryVsRequested`.
  - `SalesOrderLineCube` (`SC.Data.SalesOrderLine`): measures `lineValue`, `quantity`; dims `lineType`, `lineStatus`, `productBrand`, `productFamily`, `productCategory`, `productClass`, `customer` (note: no `productId`/`productName` dimension directly on `SalesOrderLineCube`).
  - `IssueCube` (`SC.Data.Issue`): measures `impactedValue`, `averageOpenTime`; dims `issueCategory`, `status`, `severity`, `urgency`, `triggerType`, `impactedObjectType`, `issueRegion`, `processName`.
  - `ConsolidatedInventoryCube`, `PredictedInventoryCube`, `SalesShipmentCube`.

## 5. Built-in Interoperability Production (`SC.Core.BP.SCDefaultProduction`)

Auto-starts in namespace `SC` with 7 items:
- `Bulk Upload Queue Uploads` (`SC.Core.BP.Service.QueueUploads`)
- `Bulk Upload Process Job` (`SC.Core.BP.Process.ProcessJob`)
- `Queue Scenario Analysis` (`SC.Core.BP.Service.QueueScenarioAnalysis`)
- `Run Scenario Analysis` (`SC.Core.BP.Process.RunScenarioAnalysisJob`)
- `Queue Issue Analysis` (`SC.Core.BP.Service.QueueIssueAnalysis`)
- `Run Issue Analysis` (`SC.Core.BP.Process.RunIssueAnalysisJob`)
- `Scenario Analysis Call Action` (`SC.Core.BP.Service.ScenarioAnalysisCallAction`)

## 6. Embedded Python Runtime

- **Python version inside IRIS (`%SYS.Python`):** `3.12.3`
- **`%SYS.Python.Import("iris")` inside IRIS session:** Verified working (`3@%SYS.Python`).
- **Note on CLI `/usr/irissys/bin/irispython`:** Running `/usr/irissys/bin/irispython -c "import iris"` directly raises `ModuleNotFoundError: No module named 'iris'` because the `.whl` in `/usr/irissys/dev/python/intersystems_irispython-5.3.1-...whl` is not installed into `/usr/irissys/mgr/python`; however, in-process Embedded Python (`[ Language = python ]` / `%SYS.Python`) works natively.
- **Pre-installed packages in `/usr/irissys/mgr/python`:** `pandas==2.2.2`, `numpy==2.5.1`, `networkx==3.7`, `requests==2.34.2`, `httpx==0.28.1`, `pydantic==2.11.9`, `orjson==3.12.0`, `anthropic==0.49.0`, `openai==1.109.1`, `langchain==1.2.0`, `langgraph==1.0.10`.

## 7. Verified Pitfalls & Constraints (SCO CE 2026.1-1.7.3)

1. **IPM / ZPM is NOT installed** (`zpm "version"` returns: `IPM is not installed. No namespace found with IPM enabled.`). Confirmed matches `sco-bug-reports#33`; if claiming the IPM bonus, our Dockerfile/setup script will need to install ZPM/IPM explicitly first (or verify whether `irispm`/ZPM bootstrap works on 2026.1).
2. **`/csp/sc` has `DeepSeeEnabled=0`** (`sco-bug-reports#34`), returning 403 on IRIS BI pages until enabled in `%SYS` (`Security.Applications`).
3. **Custom REST & Static UI serving:** `webgateway` proxies `/` and `/csp` to IRIS (`CSP.conf`), while custom REST dispatch web apps (e.g. `/api/shelfwatch`) can be registered cleanly in `%SYS` without touching SCO's built-in `/api/SC/*` apps.
4. **Data Model / KPI / Issue API guardrails (from `sco-bug-reports`):**
   - Custom model attributes must always specify `"required": false/true` (#31); descriptions must avoid `-`, `:`, `_`, `%` (#18).
   - KPI definitions must specify explicit `"valueType"` (e.g. `"raw"` / `"percentage"`) (#25).
   - Creating issues via `/api/SC/scdata/v1/issues` requires both `impactedObjectType` and `impactedObjectId` (#26).

## 8. CrunchCo Sample Dataset Baseline Metrics (`data/crunchco/`)

17 CSV files verified (snapshot date: **2026-12-11**):
- **Products:** 8 Gift Baskets (`PROD001`–`PROD008`) + 16 Parts (`PART001`–`PART016`), 39 BOM lines (`BOM.csv`).
- **Locations:** 1 Warehouse (`LOC-WARE-001` CrunchCo Distribution Center, Harrisburg, PA `40.264070, -76.795410`), 10 Customers (`LOC-CUST-1`..`10`), 6 Suppliers (`SUP-0001`..`6`).
- **Supplier On-Time Delivery (`supplyShipments.csv`, 1,777 rows):**
  - `SUP-0006` (Ribbon & Box Packaging): **97.4%** (262 on-time / 7 late)
  - `SUP-0001` (North Pole Confections): **94.4%** (287 / 17)
  - `SUP-0004` (Harvest Hollow Nut Co.): **92.7%** (240 / 19)
  - `SUP-0003` (Cocoa Ridge Chocolatiers): **89.5%** (247 / 29)
  - `SUP-0002` (Golden Oven Bakery): **63.7%** (186 / 106)
  - `SUP-0005` (Prairie Crunch Snacks): **59.6%** (159 / 108)
- **Inventory Expiry (`productInventory.csv`, 120 lots as of 2026-12-11, 3-week cutoff 2027-01-01):**
  - `5,091` units already expired, `64,569` units expiring within 3 weeks, `53,123` good units (>3 weeks), `1` zero-quantity lot.
- **Sales Orders (`salesOrders.csv`, 3,620 orders):**
  - `Open`: 400, `PartialShip`: 120, `FullShip`: 150, `Closed`: 2,950.
  - Orders with `CommittedDeliveryDate > RequestedDeliveryDate`: `2,665` overall, `343` among `Open` orders.
  - Top revenue basket (`salesOrderLines.csv`): `PROD007` ($79,641.15), `PROD003` ($53,091.15), `PROD008` ($50,370.84).
