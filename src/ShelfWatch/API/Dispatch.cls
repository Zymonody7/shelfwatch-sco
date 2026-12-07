/// REST API router for ShelfWatch (/api/shelfwatch)
Class ShelfWatch.API.Dispatch Extends %CSP.REST
{

Parameter HandleCorsRequest = 1;

Parameter CONTENTTYPE = "application/json";

XData UrlMap [ XMLNamespace = "http://www.intersystems.com/urlmap" ]
{
<Routes>
  <Route Url="/v1/health" Method="GET" Call="Health" />
  <Route Url="/v1/brief" Method="GET" Call="Brief" />
  <Route Url="/v1/lots/catalog" Method="GET" Call="Catalog" />
  <Route Url="/v1/lots/next/:productId" Method="GET" Call="NextLot" />
  <Route Url="/v1/lots/basket/:productId" Method="GET" Call="BasketPlan" />
  <Route Url="/v1/suppliers" Method="GET" Call="Suppliers" />
  <Route Url="/v1/humidity" Method="GET" Call="Humidity" />
  <Route Url="/v1/humidity/ingest" Method="POST" Call="HumidityIngest" />
  <Route Url="/v1/issues" Method="GET" Call="Issues" />
  <Route Url="/v1/issues/:uid/resolve" Method="POST" Call="ResolveIssue" />
  <Route Url="/v1/kpis" Method="GET" Call="Kpis" />
</Routes>
}

ClassMethod WriteJson(pJson As %String, pStatus As %String = "200 OK") As %Status
{
    set %response.Status = pStatus
    set %response.ContentType = "application/json"
    write pJson
    quit $$$OK
}

ClassMethod ReadJsonBody() As %DynamicObject
{
    set raw = ""
    if $ISOBJECT(%request.Content) {
        while '%request.Content.AtEnd {
            set raw = raw_%request.Content.Read(32000)
        }
    }
    if $ZSTRIP(raw,"*W") = "" quit ##class(%DynamicObject).%New()
    quit ##class(%DynamicAbstractObject).%FromJSON(raw)
}

ClassMethod Health() As %Status
{
    set out = ..HealthJson()
    quit ..WriteJson(out)
}

ClassMethod HealthJson() As %String [ Language = python ]
{
    import json, iris
    tables = [
        "Product", "BOM", "Location", "Supplier", "Customer", "Carrier",
        "ProductInventory", "PurchaseOrder", "SupplyShipment",
        "SalesOrder", "SalesOrderLine", "Issue", "WeatherReading"
    ]
    counts = {}
    for t in tables:
        try:
            counts[t] = int(list(iris.sql.exec(f"SELECT COUNT(*) FROM SC_Data.{t}"))[0][0])
        except Exception as e:
            counts[t] = f"error: {e}"
    return json.dumps({"ok": True, "service": "ShelfWatch", "namespace": "SC", "tableCounts": counts})
}

ClassMethod Brief() As %Status
{
    set asOf = %request.Get("asOf", "2026-12-11")
    set minDays = +%request.Get("minDays", 21)
    quit ..WriteJson(##class(ShelfWatch.Analytics.Planner).GetMorningBrief(asOf, minDays))
}

ClassMethod Catalog() As %Status
{
    set asOf = %request.Get("asOf", "2026-12-11")
    set minDays = +%request.Get("minDays", 21)
    quit ..WriteJson(##class(ShelfWatch.Analytics.Planner).GetCatalog(asOf, minDays))
}

ClassMethod NextLot(pProductId As %String) As %Status
{
    set asOf = %request.Get("asOf", "2026-12-11")
    set minDays = +%request.Get("minDays", 21)
    set res = ##class(ShelfWatch.Analytics.Planner).GetNextLot(pProductId, asOf, minDays)
    if res [ """error""" quit ..WriteJson(res, "404 Not Found")
    quit ..WriteJson(res)
}

ClassMethod BasketPlan(pProductId As %String) As %Status
{
    set asOf = %request.Get("asOf", "2026-12-11")
    set minDays = +%request.Get("minDays", 21)
    set res = ##class(ShelfWatch.Analytics.Planner).GetBasketPlan(pProductId, asOf, minDays)
    if res [ """error""" quit ..WriteJson(res, "404 Not Found")
    quit ..WriteJson(res)
}

ClassMethod Suppliers() As %Status
{
    quit ..WriteJson(##class(ShelfWatch.Analytics.Planner).GetSuppliers())
}

ClassMethod Humidity() As %Status
{
    quit ..WriteJson(##class(ShelfWatch.Analytics.Planner).GetHumidityStatus())
}

ClassMethod HumidityIngest() As %Status
{
    set body = ..ReadJsonBody()
    set mode = $SELECT(body.%IsDefined("mode"): body.mode, 1: "live")
    set hum = $SELECT(body.%IsDefined("humidityPct"): +body.humidityPct, 1: 78)
    quit ..WriteJson(##class(ShelfWatch.Analytics.Planner).IngestHumidity(mode, hum))
}

ClassMethod Issues() As %Status
{
    quit ..WriteJson(##class(ShelfWatch.Analytics.Planner).GetIssues())
}

ClassMethod ResolveIssue(pUid As %String) As %Status
{
    set body = ..ReadJsonBody()
    set note = $SELECT(body.%IsDefined("note"): body.note, 1: "Resolved by Sam (Warehouse Manager)")
    set rtype = $SELECT(body.%IsDefined("resolutionType"): body.resolutionType, 1: "manual")
    set res = ##class(ShelfWatch.Analytics.Planner).ResolveIssue(pUid, note, rtype)
    if res [ """error""" quit ..WriteJson(res, "404 Not Found")
    quit ..WriteJson(res)
}

ClassMethod Kpis() As %Status
{
    quit ..WriteJson(##class(ShelfWatch.Analytics.Planner).GetKpis())
}

}
