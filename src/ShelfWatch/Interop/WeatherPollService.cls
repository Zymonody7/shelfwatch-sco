/// Business Service ingesting live Open-Meteo weather or simulated winter storm humidity spikes into SCO Production
Class ShelfWatch.Interop.WeatherPollService Extends Ens.BusinessService
{

Parameter ADAPTER = "";

Method OnProcessInput(pInput As %RegisteredObject, Output pOutput As %RegisteredObject) As %Status
{
    set tSC = $$$OK
    try {
        set mode = "live"
        set customHum = 78
        if $ISOBJECT(pInput) && pInput.%IsA("%DynamicObject") {
            if pInput.%IsDefined("mode") set mode = pInput.mode
            if pInput.%IsDefined("humidityPct") set customHum = +pInput.humidityPct
        }
        set payloadJson = ..FetchWeatherPayload(mode, customHum)
        set payload = ##class(%DynamicAbstractObject).%FromJSON(payloadJson)

        set msg = ##class(ShelfWatch.Interop.WeatherReadingMsg).%New()
        set msg.Uid = payload.uid
        set msg.LocationId = payload.locationId
        set msg.RecordedAt = payload.recordedAt
        set msg.TemperatureC = payload.temperatureC
        set msg.HumidityPct = payload.humidityPct
        set msg.DewPointC = payload.dewPointC
        set msg.RiskLevel = payload.riskLevel
        set msg.Source = payload.source
        set msg.Mode = mode

        set tSC = ..SendRequestSync("ShelfWatch Humidity Alert", msg, .pOutput, 30)
    } catch ex {
        set tSC = ex.AsStatus()
    }
    quit tSC
}

ClassMethod FetchWeatherPayload(pMode As %String = "live", pCustomHumidity As %Numeric = 78) As %String [ Language = python ]
{
    import datetime, json, uuid, iris

    loc_id = "LOC-WARE-001"
    now_str = datetime.datetime.utcnow().strftime("%Y-%m-%d %H:%M:%S")
    uid_suffix = datetime.datetime.utcnow().strftime("%Y%m%d%H%M%S") + "-" + uuid.uuid4().hex[:4]

    if pMode == "storm":
        # Anchor storm reading +1 hour after latest recorded snapshot point
        max_rec = list(iris.sql.exec("SELECT MAX(recordedAt) FROM SC_Data.WeatherReading"))[0][0]
        try:
            base_dt = datetime.datetime.strptime(str(max_rec)[:19], "%Y-%m-%d %H:%M:%S")
            now_str = (base_dt + datetime.timedelta(hours=1)).strftime("%Y-%m-%d %H:%M:%S")
        except Exception:
            now_str = "2026-12-11 12:00:00"
        hum = round(float(pCustomHumidity or 78.0), 1)
        temp = 11.4
        dew = round(temp - ((100.0 - hum) / 5.0), 1)
        source = "SimulatedStorm"
    else:
        # Live Open-Meteo weather query for Harrisburg, PA (40.264070, -76.795410)
        try:
            import requests
            url = (
                "https://api.open-meteo.com/v1/forecast"
                "?latitude=40.264070&longitude=-76.795410"
                "&current=relative_humidity_2m,temperature_2m,dew_point_2m"
                "&timezone=America/New_York"
            )
            resp = requests.get(url, timeout=8)
            resp.raise_for_status()
            cur = resp.json().get("current", {})
            hum = round(float(cur["relative_humidity_2m"]), 1)
            temp = round(float(cur["temperature_2m"]), 1)
            dew = round(float(cur.get("dew_point_2m", temp - ((100.0 - hum) / 5.0))), 1)
            ts = str(cur.get("time", "")).replace("T", " ")
            if len(ts) == 16:
                ts += ":00"
            now_str = ts or now_str
            source = "OpenMeteoLive"
        except Exception:
            hum = 63.0
            temp = 2.8
            dew = -4.6
            source = "LiveFallback"

    risk = "WARNING" if hum >= 65.0 else ("WATCH" if hum >= 60.0 else "NORMAL")
    return json.dumps({
        "uid": f"WR-{loc_id}-{uid_suffix}",
        "locationId": loc_id,
        "recordedAt": now_str,
        "temperatureC": temp,
        "humidityPct": hum,
        "dewPointC": dew,
        "riskLevel": risk,
        "source": source
    })
}

}
