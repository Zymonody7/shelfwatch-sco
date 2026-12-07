/// Idempotent bootstrap for ShelfWatch inside SCO Community Edition (namespace SC)
Class ShelfWatch.Setup Extends %RegisteredObject
{

ClassMethod Run(pDataDir As %String = "/home/irisowner/shelfwatch/data") As %Status
{
    set tSC = $$$OK
    try {
        write "[ShelfWatch] 1. Configuring %SYS security, DeepSeeEnabled, and /api/shelfwatch ...",!
        do ..ConfigureSystem()

        write "[ShelfWatch] 2. Registering custom SCO WeatherReading model ...",!
        do ..EnsureWeatherModel()

        write "[ShelfWatch] 3. Compiling ShelfWatch cubes ...",!
        for cls = "ShelfWatch.Cube.InventoryShelfLifeCube","ShelfWatch.Cube.ProductRevenueCube","ShelfWatch.Cube.WarehouseHumidityCube" {
            set sc = $SYSTEM.OBJ.Compile(cls, "ck")
            if $$$ISERR(sc) do $SYSTEM.OBJ.DisplayError(sc)
        }

        write "[ShelfWatch] 4. Loading CrunchCo and WeatherReading datasets ...",!
        set loadRes = ##class(ShelfWatch.Loader).LoadAll(pDataDir_"/crunchco")
        write "  CrunchCo load: ",$EXTRACT(loadRes,1,240),"...",!
        set wRes = ##class(ShelfWatch.Loader).LoadWeatherCsv(pDataDir_"/weather_history.csv")
        write "  Weather load: ",wRes,!

        write "[ShelfWatch] 5. Building built-in and ShelfWatch DeepSee cubes ...",!
        set buildBuiltin = ..NeedsBuiltinCubeBuild()
        if buildBuiltin {
            for cube = "SupplyShipmentCube","ProductInventoryCube","SalesOrderCube","SalesOrderLineCube","IssueCube","ConsolidatedInventoryCube","PredictedInventoryCube","SalesShipmentCube" {
                set sc = ##class(%DeepSee.Utils).%BuildCube(cube, 1, 0)
                write "  Cube ",cube," -> ",$SELECT($$$ISOK(sc):"OK",1:$SYSTEM.Status.GetErrorText(sc)),!
            }
        } else {
            write "  Built-in SCO cubes already populated and healthy; skipping rebuild.",!
        }
        for cube = "ShelfWatchInventoryCube","ShelfWatchRevenueCube","ShelfWatchHumidityCube" {
            set sc = ##class(%DeepSee.Utils).%BuildCube(cube, 1, 0)
            write "  Cube ",cube," -> ",$SELECT($$$ISOK(sc):"OK",1:$SYSTEM.Status.GetErrorText(sc)),!
        }

        write "[ShelfWatch] 6. Registering 5 native SCO Business KPIs ...",!
        do ..EnsureBusinessKpis()

        write "[ShelfWatch] 7. Wiring Interoperability services into SC.Core.BP.SCDefaultProduction ...",!
        do ..EnsureProductionItems()

        write "[ShelfWatch] 8. Seeding baseline operational issues if empty ...",!
        do ..SeedBaselineIssues()

        write "[ShelfWatch] Setup complete.",!
    } catch ex {
        set tSC = ex.AsStatus()
        do $SYSTEM.OBJ.DisplayError(tSC)
    }
    quit tSC
}

ClassMethod ConfigureSystem()
{
    new $NAMESPACE
    set $NAMESPACE = "%SYS"

    // Ensure SuperUser and _SYSTEM do not block REST calls with ChangePassword=1
    for user = "SuperUser","_SYSTEM" {
        if ##class(Security.Users).Exists(user) {
            kill p
            set p("Password") = "SYS"
            set p("ChangePassword") = 0
            set p("PasswordNeverExpires") = 1
            do ##class(Security.Users).Modify(user, .p)
        }
    }

    // Fix SCO CE Bug #34: enable DeepSee/BI on /csp/sc
    if ##class(Security.Applications).Exists("/csp/sc") {
        kill app
        set app("DeepSeeEnabled") = 1
        do ##class(Security.Applications).Modify("/csp/sc", .app)
    }

    // Register /api/shelfwatch REST web app in SC
    kill props
    set props("NameSpace") = "SC"
    set props("DispatchClass") = "ShelfWatch.API.Dispatch"
    set props("AutheEnabled") = 64
    set props("Enabled") = 1
    set props("DeepSeeEnabled") = 1
    set props("MatchRoles") = ":%All"
    set props("Description") = "ShelfWatch Holiday Rush REST API"
    if ##class(Security.Applications).Exists("/api/shelfwatch") {
        do ##class(Security.Applications).Modify("/api/shelfwatch", .props)
    } else {
        do ##class(Security.Applications).Create("/api/shelfwatch", .props)
    }
}

ClassMethod EnsureWeatherModel() As %String [ Language = python ]
{
    import base64, json, urllib.request, urllib.error

    auth = base64.b64encode(b"SuperUser:SYS").decode()
    base = "http://localhost:52773/api/SC/scmodel/v1"

    def call(method, path, payload=None):
        data = json.dumps(payload).encode() if payload is not None else None
        headers = {"Authorization": f"Basic {auth}", "Accept": "application/json"}
        if data is not None:
            headers["Content-Type"] = "application/json"
        req = urllib.request.Request(base + path, data=data, headers=headers, method=method)
        try:
            with urllib.request.urlopen(req, timeout=90) as resp:
                return resp.status, resp.read().decode()
        except urllib.error.HTTPError as e:
            return e.code, e.read().decode()

    st, body = call("GET", "/objects/WeatherReading")
    if st == 200:
        return "WeatherReading already exists"

    # Obey SCO Bug #31 (explicit required 0/1) and Bug #18 (no hyphen/colon/underscore/percent in descriptions)
    model = {
        "objectName": "WeatherReading",
        "description": "Warehouse weather and humidity telemetry reading",
        "attributes": [
            {"name": "locationId", "dataType": "String", "maxLength": 64, "required": 1, "description": "Warehouse location identifier"},
            {"name": "recordedAt", "dataType": "DateTime", "required": 1, "description": "Timestamp of weather reading"},
            {"name": "temperatureC", "dataType": "Numeric", "required": 0, "description": "Ambient temperature in Celsius"},
            {"name": "humidityPct", "dataType": "Numeric", "required": 1, "description": "Relative humidity percentage"},
            {"name": "dewPointC", "dataType": "Numeric", "required": 0, "description": "Dew point in Celsius"},
            {"name": "riskLevel", "dataType": "String", "maxLength": 32, "required": 0, "description": "Computed moisture risk level"},
            {"name": "source", "dataType": "String", "maxLength": 64, "required": 0, "description": "Telemetry data source"}
        ]
    }
    st2, body2 = call("POST", "/objects", model)
    print(f"  POST /scmodel/v1/objects WeatherReading -> HTTP {st2}: {body2[:200]}")
    st3, body3 = call("POST", "/updatecustomapi", {})
    print(f"  POST /scmodel/v1/updatecustomapi -> HTTP {st3}: {body3[:200]}")
    return body2
}

ClassMethod NeedsBuiltinCubeBuild() As %Boolean [ Language = python ]
{
    import base64, json, urllib.request, iris
    try:
        cnt = int(list(iris.sql.exec("SELECT COUNT(*) FROM SC_Data.SalesOrder"))[0][0])
        if cnt < 3620:
            return 1
        auth = base64.b64encode(b"SuperUser:SYS").decode()
        for kpi in ("SupplierOnTimeDelivery", "LateOpenSalesOrders"):
            req = urllib.request.Request(
                f"http://localhost:52773/api/SC/scbi/v1/kpi/values/{kpi}",
                headers={"Authorization": f"Basic {auth}"},
            )
            with urllib.request.urlopen(req, timeout=10) as resp:
                data = json.loads(resp.read().decode())
                if not data.get("values"):
                    return 1
        return 0
    except Exception:
        return 1
}

ClassMethod EnsureBusinessKpis() As %String [ Language = python ]
{
    import base64, json, urllib.request, urllib.error

    auth = base64.b64encode(b"SuperUser:SYS").decode()
    base = "http://localhost:52773/api/SC/scbi/v1"

    def call(method, path, payload=None):
        data = json.dumps(payload).encode() if payload is not None else None
        headers = {"Authorization": f"Basic {auth}", "Accept": "application/json"}
        if data is not None:
            headers["Content-Type"] = "application/json"
        req = urllib.request.Request(base + path, data=data, headers=headers, method=method)
        try:
            with urllib.request.urlopen(req, timeout=90) as resp:
                return resp.status, resp.read().decode()
        except urllib.error.HTTPError as e:
            return e.code, e.read().decode()

    kpis = [
        {
            "name": "SupplierOnTimeDelivery",
            "label": "Supplier OnTime Delivery Rate",
            "description": "Percentage of delivered supply shipments arriving on or before requested date",
            "type": "DeepSee",
            "baseObject": "SupplyShipment",
            "status": "Active",
            "watchingThreshold": 85,
            "warningThreshold": 70,
            "issueKpi": False,
            "deepseeKpiSpec": {
                "namespace": "SC",
                "cube": "SupplyShipmentCube",
                "valueType": "percentage",
                "kpiConditions": [
                    "{[actualVsRequestedDelivery].[H1].[status].[OnTime],[actualVsRequestedDelivery].[H1].[status].[Early]}"
                ],
                "baseConditions": [
                    "[status].[H1].[status].[Delivered]"
                ],
                "kpiDimensions": [
                    {"name": "supplier", "label": "Supplier", "cubeDimension": "[supplier].[H1].[name]"}
                ]
            }
        },
        {
            "name": "ExpiringInventoryPct",
            "label": "At Risk Expiring Inventory Pct",
            "description": "Percentage of in stock inventory expired or expiring within 21 days of Dec 11",
            "type": "DeepSee",
            "baseObject": "ProductInventory",
            "status": "Active",
            "watchingThreshold": 25,
            "warningThreshold": 45,
            "issueKpi": False,
            "deepseeKpiSpec": {
                "namespace": "SC",
                "cube": "ShelfWatchInventoryCube",
                "kpiMeasure": "totalQuantity",
                "valueType": "percentage",
                "kpiConditions": [
                    "{[shelfLifeBucket].[H1].[bucket].[Expired],[shelfLifeBucket].[H1].[bucket].[Expiring3Weeks]}"
                ],
                "baseConditions": [
                    "{[shelfLifeBucket].[H1].[bucket].[Expired],[shelfLifeBucket].[H1].[bucket].[Expiring3Weeks],[shelfLifeBucket].[H1].[bucket].[Good]}"
                ],
                "kpiDimensions": [
                    {"name": "productId", "label": "Product", "cubeDimension": "[productId].[H1].[productId]"}
                ]
            }
        },
        {
            "name": "LateOpenSalesOrders",
            "label": "Late Open Sales Orders",
            "description": "Count of open sales orders whose committed delivery exceeds requested date",
            "type": "DeepSee",
            "baseObject": "SalesOrder",
            "status": "Active",
            "watchingThreshold": 100,
            "warningThreshold": 250,
            "issueKpi": False,
            "deepseeKpiSpec": {
                "namespace": "SC",
                "cube": "SalesOrderCube",
                "valueType": "raw",
                "kpiConditions": [
                    "[orderStatus].[H1].[orderStatus].[Open]",
                    "[latestDeliveryVsRequested].[H1].[status].[Late]"
                ],
                "kpiDimensions": [
                    {"name": "customer", "label": "Customer", "cubeDimension": "[customer].[H1].[name]"}
                ]
            }
        },
        {
            "name": "TotalRevenueByProduct",
            "label": "Total Revenue By Product",
            "description": "Total sales order line revenue broken down by holiday gift basket",
            "type": "DeepSee",
            "baseObject": "SalesOrderLine",
            "status": "Active",
            "issueKpi": False,
            "deepseeKpiSpec": {
                "namespace": "SC",
                "cube": "ShelfWatchRevenueCube",
                "kpiMeasure": "totalRevenue",
                "valueType": "raw",
                "kpiDimensions": [
                    {"name": "productName", "label": "Product Name", "cubeDimension": "[productName].[H1].[productName]"}
                ]
            }
        },
        {
            "name": "WarehouseHumidityAlert",
            "label": "Warehouse Max Humidity Pct",
            "description": "Peak warehouse relative humidity monitoring for candy and cookie spoilage",
            "type": "DeepSee",
            "baseObject": "WeatherReading",
            "status": "Active",
            "watchingThreshold": 60,
            "warningThreshold": 65,
            "issueKpi": True,
            "defaultIssueSeverity": 4,
            "deepseeKpiSpec": {
                "namespace": "SC",
                "cube": "ShelfWatchHumidityCube",
                "kpiMeasure": "maxHumidity",
                "valueType": "raw",
                "kpiDimensions": [
                    {"name": "locationId", "label": "Warehouse", "cubeDimension": "[locationId].[H1].[locationId]"}
                ]
            }
        }
    ]

    results = {}
    for k in kpis:
        name = k["name"]
        st, _ = call("GET", f"/kpi/definitions/{name}")
        if st == 200:
            st2, b2 = call("PUT", f"/kpi/definitions/{name}", k)
        else:
            st2, b2 = call("POST", "/kpi/definitions", k)
        st_v, b_v = call("GET", f"/kpi/values/{name}")
        print(f"  KPI {name}: save={st2}, value_check={st_v} -> {b_v[:160]}")
        results[name] = {"save": st2, "value": st_v}
    return json.dumps(results)
}

ClassMethod EnsureProductionItems()
{
    set prodName = "SC.Core.BP.SCDefaultProduction"
    set prod = ##class(Ens.Config.Production).%OpenId(prodName)
    if '$ISOBJECT(prod) quit

    set changed = 0
    if '$ISOBJECT(..FindProdItem(prod, "ShelfWatch Humidity Alert")) {
        set item = ##class(Ens.Config.Item).%New()
        set item.Name = "ShelfWatch Humidity Alert"
        set item.ClassName = "ShelfWatch.Interop.HumidityAlertProcess"
        set item.Category = "ShelfWatch"
        set item.Enabled = 1
        do prod.Items.Insert(item)
        set changed = 1
    }
    if '$ISOBJECT(..FindProdItem(prod, "ShelfWatch Weather Poll")) {
        set item2 = ##class(Ens.Config.Item).%New()
        set item2.Name = "ShelfWatch Weather Poll"
        set item2.ClassName = "ShelfWatch.Interop.WeatherPollService"
        set item2.Category = "ShelfWatch"
        set item2.Enabled = 1
        do prod.Items.Insert(item2)
        set changed = 1
    }
    if changed {
        set sc = prod.%Save()
        if $$$ISOK(sc) {
            do ##class(Ens.Director).UpdateProduction()
        }
    }
}

ClassMethod FindProdItem(pProd As Ens.Config.Production, pName As %String) As Ens.Config.Item
{
    for i=1:1:pProd.Items.Count() {
        set it = pProd.Items.GetAt(i)
        if it.Name = pName return it
    }
    quit ""
}

ClassMethod SeedBaselineIssues() As %String [ Language = python ]
{
    import json, iris

    cnt = list(iris.sql.exec("SELECT COUNT(*) FROM SC_Data.Issue"))[0][0]
    if cnt > 0:
        return json.dumps({"seeded": 0, "existing": int(cnt)})

    seeds = [
        {
            "uid": "ISS-SUP-0005-DELAY",
            "description": "Prairie Crunch Snacks (SUP-0005) OTD at 59.6% (108 late), impacting Snack Box & Party Tray orders.",
            "issueCategory": "SupplierDelay",
            "issueRegion": "Omaha -> Harrisburg",
            "triggerType": "KPI",
            "triggerObjectId": "SupplierOnTimeDelivery",
            "impactedObjectType": "Supplier",
            "impactedObjectId": "SUP-0005",
            "severity": 5,
            "urgency": 4,
            "source": "ShelfWatchSeed",
        },
        {
            "uid": "ISS-EXP-PART004-RISK",
            "description": "Gingerbread Cookies (PART004) has 480 expired/expiring units, leaving 233 shippable for gift baskets.",
            "issueCategory": "InventoryExpiry",
            "issueRegion": "Harrisburg, PA",
            "triggerType": "KPI",
            "triggerObjectId": "ExpiringInventoryPct",
            "impactedObjectType": "Product",
            "impactedObjectId": "PART004",
            "severity": 4,
            "urgency": 5,
            "source": "ShelfWatchSeed",
        },
    ]

    seeded = 0
    for s in seeds:
        sc = iris.cls("ShelfWatch.Interop.HumidityAlertProcess").CreateIssue(
            s["uid"], s["description"], s["issueCategory"], s["issueRegion"],
            s["triggerType"], s["triggerObjectId"],
            s["impactedObjectType"], s["impactedObjectId"], "",
            "ShelfWatch.Setup", s["source"], s["severity"], s["urgency"]
        )
        if sc == 1:
            seeded += 1

    try:
        iris.cls("%DeepSee.Utils")._SynchronizeCube("IssueCube", 0)
    except Exception:
        pass
    return json.dumps({"seeded": seeded})
}

}
