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
  <Route Url="/v1/reports/pdf" Method="GET" Call="ExportPdfGet" />
  <Route Url="/v1/reports/pdf" Method="POST" Call="ExportPdfPost" />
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

ClassMethod StreamPdf(pTitle As %String, pWidgetsCsv As %String, pAsOf As %String, pMinDays As %Integer) As %Status
{
    set b64 = ##class(ShelfWatch.Analytics.PdfReport).GeneratePdfBase64(pTitle, pWidgetsCsv, pAsOf, pMinDays)
    set rawBytes = $SYSTEM.Encryption.Base64Decode(b64)
    set %response.Status = "200 OK"
    set %response.ContentType = "application/pdf"
    do %response.SetHeader("Content-Disposition", "attachment; filename=""shelfwatch-iris-bi-report.pdf""")
    write rawBytes
    quit $$$OK
}

ClassMethod ExportPdfGet() As %Status
{
    set title = %request.Get("title", "CrunchCo Monday Morning Dispatch")
    set widgets = %request.Get("widgets", "kpis,actions,revenue,suppliers,humidity,fefo")
    set asOf = %request.Get("asOf", "2026-12-11")
    set minDays = +%request.Get("minDays", 21)
    quit ..StreamPdf(title, widgets, asOf, minDays)
}

ClassMethod ExportPdfPost() As %Status
{
    set body = ..ReadJsonBody()
    set title = $SELECT(body.%IsDefined("title"): body.title, 1: "CrunchCo Monday Morning Dispatch")
    set asOf = $SELECT(body.%IsDefined("asOf"): body.asOf, 1: "2026-12-11")
    set minDays = $SELECT(body.%IsDefined("minDays"): +body.minDays, 1: 21)
    set widgets = "kpis,actions,revenue,suppliers,humidity,fefo"
    if body.%IsDefined("widgets") {
        set wObj = body.widgets
        if $ISOBJECT(wObj) && wObj.%IsA("%DynamicArray") {
            set widgets = ""
            set iter = wObj.%GetIterator()
            while iter.%GetNext(.k, .v) {
                set widgets = widgets_$SELECT(widgets="":"",1:",")_v
            }
        } elseif '$ISOBJECT(wObj) {
            set widgets = wObj
        }
    }
    quit ..StreamPdf(title, widgets, asOf, minDays)
}

}
