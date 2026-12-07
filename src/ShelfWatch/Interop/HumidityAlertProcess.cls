/// Business Process that stores weather telemetry, syncs ShelfWatchHumidityCube, and raises SCO Issues when humidity >= 65%
Class ShelfWatch.Interop.HumidityAlertProcess Extends Ens.BusinessProcess
{

Method OnRequest(pRequest As ShelfWatch.Interop.WeatherReadingMsg, Output pResponse As Ens.StringContainer) As %Status
{
    set tSC = $$$OK
    set pResponse = ##class(Ens.StringContainer).%New()
    try {
        set resJson = ..PersistAndEvaluate(pRequest.Uid, pRequest.LocationId, pRequest.RecordedAt, pRequest.TemperatureC, pRequest.HumidityPct, pRequest.DewPointC, pRequest.RiskLevel, pRequest.Source)
        set pResponse.StringValue = resJson
    } catch ex {
        set tSC = ex.AsStatus()
    }
    quit tSC
}

ClassMethod PersistAndEvaluate(pUid As %String, pLoc As %String, pRecAt As %String, pTemp As %Numeric, pHum As %Numeric, pDew As %Numeric, pRisk As %String, pSrc As %String) As %String [ Language = python ]
{
    import json, iris

    # Persist reading idempotently into SC_Data.WeatherReading
    existing = list(iris.sql.exec("SELECT ID FROM SC_Data.WeatherReading WHERE uid=?", pUid))
    if not existing:
        iris.sql.exec(
            "INSERT INTO SC_Data.WeatherReading (uid, locationId, recordedAt, temperatureC, humidityPct, dewPointC, riskLevel, source) "
            "VALUES (?, ?, ?, ?, ?, ?, ?, ?)",
            pUid, pLoc, pRecAt, float(pTemp), float(pHum), float(pDew), pRisk, pSrc
        )

    # Rebuild ShelfWatchHumidityCube (WeatherReading has ~50 rows, <50ms, no DSTIME needed)
    try:
        iris.cls("%DeepSee.Utils")._BuildCube("ShelfWatchHumidityCube", 1, 0)
    except Exception:
        pass

    issue_uid = None
    issue_created = False
    hum_val = float(pHum)
    if hum_val >= 65.0:
        open_existing = list(iris.sql.exec(
            "SELECT uid FROM SC_Data.Issue WHERE issueCategory='HumidityRisk' AND impactedObjectId=? AND status='open'",
            pLoc
        ))
        if open_existing:
            issue_uid = open_existing[0][0]
        else:
            issue_uid = f"ISS-HUM-{pUid[-12:]}"
            desc = f"Warehouse {pLoc} humidity {hum_val:.1f}% RH ({pSrc}): candy canes and cookies at spoilage risk."
            issue_data = json.dumps({
                "humidityPct": hum_val,
                "temperatureC": float(pTemp),
                "dewPointC": float(pDew),
                "source": pSrc,
                "affectedParts": ["PART001", "PART002", "PART003", "PART004", "PART006", "PART013"],
                "recommendedAction": "Activate Zone-B dehumidifiers, inspect candy cane & cookie seals, prioritize FEFO shipment."
            })
            sc = iris.cls("ShelfWatch.Interop.HumidityAlertProcess").CreateIssue(
                issue_uid, desc, "HumidityRisk", "Harrisburg, PA",
                "BPL", "ShelfWatchHumidityCube",
                "Location", pLoc, issue_data,
                "ShelfWatch.Interop.HumidityAlertProcess", pSrc,
                4 if hum_val < 75.0 else 5,
                4 if hum_val < 75.0 else 5
            )
            if sc == 1:
                issue_created = True
                try:
                    iris.cls("%DeepSee.Utils")._BuildCube("IssueCube", 1, 0)
                except Exception:
                    pass

    return json.dumps({
        "uid": pUid,
        "locationId": pLoc,
        "recordedAt": pRecAt,
        "temperatureC": float(pTemp),
        "humidityPct": hum_val,
        "dewPointC": float(pDew),
        "riskLevel": pRisk,
        "source": pSrc,
        "issueUid": issue_uid,
        "issueCreated": issue_created
    })
}

ClassMethod CreateIssue(pUid As %String, pDesc As %String, pCategory As %String, pRegion As %String, pTriggerType As %String, pTriggerObj As %String, pImpactedType As %String, pImpactedId As %String, pIssueData As %String, pProcessName As %String, pSource As %String, pSeverity As %Integer, pUrgency As %Integer) As %Integer
{
    set iss = ##class(SC.Data.Issue).%New()
    set iss.uid = pUid
    set iss.description = $EXTRACT(pDesc, 1, 128)
    set iss.issueCategory = pCategory
    set iss.issueRegion = pRegion
    set iss.triggerType = pTriggerType
    set iss.triggerObjectId = pTriggerObj
    set iss.impactedObjectType = pImpactedType
    set iss.impactedObjectId = pImpactedId
    set iss.issueData = pIssueData
    set iss.processName = pProcessName
    set iss.source = pSource
    set iss.severity = +pSeverity
    set iss.urgency = +pUrgency
    set iss.status = "open"
    set sc = iss.%Save()
    if $$$ISERR(sc) {
        do $SYSTEM.OBJ.DisplayError(sc)
        quit 0
    }
    quit 1
}

Storage Default
{
<Type>%Storage.Persistent</Type>
}

}
