/// Embedded Python analytics and decision planner for ShelfWatch (FEFO, BOM, Suppliers, Humidity, Morning Brief)
Class ShelfWatch.Analytics.Planner Extends %RegisteredObject
{

ClassMethod MoistureSensitivityMap() As %String [ Language = python ]
{
    import json
    return json.dumps({
        "PART001": {"sensitive": True, "factor": "high", "reason": "Sugar candy canes turn sticky above 60% RH"},
        "PART002": {"sensitive": True, "factor": "high", "reason": "Peppermint bark sugar-blooms in damp air"},
        "PART003": {"sensitive": True, "factor": "high", "reason": "Butter sugar cookies go stale rapidly above 60% RH"},
        "PART004": {"sensitive": True, "factor": "high", "reason": "Gingerbread cookies soften and lose crispness"},
        "PART005": {"sensitive": True, "factor": "medium", "reason": "Gingerbread kit icing & biscuit moisture-sensitive"},
        "PART006": {"sensitive": True, "factor": "high", "reason": "Shortbread tins absorb ambient dampness"},
        "PART013": {"sensitive": True, "factor": "medium", "reason": "Caramel popcorn loses crunch in high humidity"},
        "PART014": {"sensitive": True, "factor": "medium", "reason": "Granola bars soften above 65% RH"},
        "PART015": {"sensitive": True, "factor": "medium", "reason": "Chocolate pretzels risk sugar bloom & staleness"},
    })
}

ClassMethod GetNextLot(pProductId As %String, pAsOf As %String = "2026-12-11", pMinDays As %Integer = 21) As %String [ Language = python ]
{
    import datetime, json, iris

    as_of_str = (pAsOf or "2026-12-11")[:10]
    min_days = int(pMinDays if pMinDays is not None else 21)
    as_of_dt = datetime.date.fromisoformat(as_of_str)
    cutoff_dt = as_of_dt + datetime.timedelta(days=min_days)
    cutoff_str = cutoff_dt.isoformat()

    prod_rows = list(iris.sql.exec(
        "SELECT uid, name, type, productCategory, productFamily FROM SC_Data.Product WHERE uid=?",
        pProductId
    ))
    if not prod_rows:
        return json.dumps({"error": f"Unknown productId: {pProductId}"})
    pr = prod_rows[0]

    hum_rows = list(iris.sql.exec(
        "SELECT TOP 1 humidityPct, temperatureC, riskLevel, recordedAt, source "
        "FROM SC_Data.WeatherReading ORDER BY recordedAt DESC, ID DESC"
    ))
    cur_hum = float(hum_rows[0][0]) if hum_rows else 61.9
    cur_risk = hum_rows[0][2] if hum_rows else "WATCH"

    sens_map = json.loads(iris.cls("ShelfWatch.Analytics.Planner").MoistureSensitivityMap())
    sens_info = sens_map.get(pProductId, {"sensitive": False, "factor": "low", "reason": "Standard dry or sealed packaging"})
    hum_penalty_days = 0
    if sens_info["sensitive"] and cur_hum >= 65.0:
        hum_penalty_days = 14 if sens_info["factor"] == "high" else 7

    lots_rs = iris.sql.exec(
        "SELECT uid, lotNumber, siteLocationId, quantity, quantityUom, expirationDate, status "
        "FROM SC_Data.ProductInventory WHERE productId=? ORDER BY expirationDate ASC, uid ASC",
        pProductId
    )

    selected = None
    other_good = []
    skipped = []
    total_qty = 0.0
    shippable_qty = 0.0
    expiring_soon_qty = 0.0
    expired_qty = 0.0

    for uid, lot_no, loc_id, qty_raw, uom, exp_raw, st in lots_rs:
        qty = float(qty_raw or 0)
        exp_str = str(exp_raw or "")[:10]
        exp_full = str(exp_raw or "")[:19]
        total_qty += qty

        days_rem = None
        eff_days = None
        if exp_str:
            exp_dt = datetime.date.fromisoformat(exp_str)
            days_rem = (exp_dt - as_of_dt).days
            eff_days = days_rem - hum_penalty_days

        lot_obj = {
            "uid": uid,
            "lotNumber": lot_no or ("LOT-" + uid[:8].upper()),
            "locationId": loc_id,
            "quantity": qty,
            "uom": uom or "Each",
            "expirationDate": exp_full,
            "daysRemaining": days_rem,
            "effectiveDaysRemaining": eff_days,
            "humidityPenaltyDays": hum_penalty_days,
        }

        if qty <= 0:
            lot_obj["skipReason"] = "OUT_OF_STOCK"
            lot_obj["skipDetail"] = "Quantity is 0"
            skipped.append(lot_obj)
        elif not exp_str or exp_str < as_of_str:
            expired_qty += qty
            lot_obj["skipReason"] = "EXPIRED"
            lot_obj["skipDetail"] = f"Expired before snapshot {as_of_str}"
            skipped.append(lot_obj)
        elif exp_str <= cutoff_str:
            expiring_soon_qty += qty
            lot_obj["skipReason"] = f"EXPIRING_WITHIN_{min_days}D"
            lot_obj["skipDetail"] = f"Expires {exp_str} (within {min_days}-day shipping buffer ending {cutoff_str})"
            skipped.append(lot_obj)
        else:
            shippable_qty += qty
            if selected is None:
                lot_obj["selectedReason"] = "NEXT_EXPIRING_VALID_FEFO"
                selected = lot_obj
            else:
                other_good.append(lot_obj)

    return json.dumps({
        "product": {
            "uid": pr[0], "name": pr[1], "type": pr[2],
            "category": pr[3], "family": pr[4],
            "moistureSensitive": sens_info["sensitive"],
            "moistureFactor": sens_info["factor"],
            "moistureNote": sens_info["reason"],
        },
        "asOf": as_of_str,
        "minDays": min_days,
        "cutoffDate": cutoff_str,
        "warehouseHumidity": {
            "humidityPct": cur_hum,
            "riskLevel": cur_risk,
            "humidityPenaltyDays": hum_penalty_days,
        },
        "selectedLot": selected,
        "otherGoodLots": other_good,
        "skippedLots": skipped,
        "summary": {
            "totalQty": round(total_qty, 2),
            "shippableQty": round(shippable_qty, 2),
            "expiringSoonQty": round(expiring_soon_qty, 2),
            "expiredQty": round(expired_qty, 2),
        },
    })
}

ClassMethod GetBasketPlan(pProductId As %String, pAsOf As %String = "2026-12-11", pMinDays As %Integer = 21) As %String [ Language = python ]
{
    import json, math, iris

    prod_rows = list(iris.sql.exec(
        "SELECT uid, name, type, productCategory, productFamily FROM SC_Data.Product WHERE uid=?",
        pProductId
    ))
    if not prod_rows:
        return json.dumps({"error": f"Unknown basket productId: {pProductId}"})
    pr = prod_rows[0]

    bom_rows = list(iris.sql.exec(
        "SELECT uid, itemId, quantity, unitOfMeasure, isAlternate, substituteFor "
        "FROM SC_Data.BOM WHERE productId=? ORDER BY uid ASC",
        pProductId
    ))

    # Map inbound supply shipments in transit by productId
    inbound_map = {}
    in_rs = iris.sql.exec(
        "SELECT l.productId, s.supplierId, sup.name, s.estimatedTimeOfArrival, s.requestedTimeOfArrival, l.quantityShipped "
        "FROM SC_Data.SupplyShipmentLine l "
        "JOIN SC_Data.SupplyShipment s ON l.supplyShipmentId = s.uid "
        "LEFT JOIN SC_Data.Supplier sup ON s.supplierId = sup.uid "
        "WHERE s.deliveredDateTime IS NULL"
    )
    for pid, sid, sname, eta, req, qship in in_rs:
        inbound_map.setdefault(pid, []).append({
            "supplierId": sid,
            "supplierName": sname or sid,
            "eta": str(eta or "")[:10],
            "requested": str(req or "")[:10],
            "delayed": bool(eta and req and str(eta)[:10] > str(req)[:10]),
            "qty": float(qship or 0),
        })

    components = []
    max_baskets = None
    bottleneck = None
    for bom_uid, item_id, req_qty_raw, uom, is_alt, sub_for in bom_rows:
        req_qty = float(req_qty_raw or 1)
        lot_data = json.loads(iris.cls("ShelfWatch.Analytics.Planner").GetNextLot(item_id, pAsOf, pMinDays))
        ship_qty = float(lot_data["summary"]["shippableQty"])
        supported = int(math.floor(ship_qty / req_qty)) if req_qty > 0 else 0
        if max_baskets is None or supported < max_baskets:
            max_baskets = supported
            bottleneck = {
                "itemId": item_id,
                "name": lot_data["product"]["name"],
                "supportedBaskets": supported,
                "shippableQty": ship_qty,
                "requiredPerBasket": req_qty,
            }
        components.append({
            "bomId": bom_uid,
            "itemId": item_id,
            "name": lot_data["product"]["name"],
            "category": lot_data["product"]["category"],
            "moistureSensitive": lot_data["product"]["moistureSensitive"],
            "requiredPerBasket": req_qty,
            "uom": uom or "EACH",
            "shippableQty": ship_qty,
            "expiringSoonQty": lot_data["summary"]["expiringSoonQty"],
            "expiredQty": lot_data["summary"]["expiredQty"],
            "basketsSupported": supported,
            "selectedLot": lot_data["selectedLot"],
            "inboundShipments": inbound_map.get(item_id, [])[:3],
        })

    # Open sales orders requesting this basket
    open_orders = []
    open_qty_total = 0.0
    open_rev_total = 0.0
    so_rs = iris.sql.exec(
        "SELECT o.uid, o.customerId, c.name, o.requestedDeliveryDate, o.committedDeliveryDate, l.quantity, l.value "
        "FROM SC_Data.SalesOrderLine l "
        "JOIN SC_Data.SalesOrder o ON l.salesOrderId = o.uid "
        "LEFT JOIN SC_Data.Customer c ON o.customerId = c.uid "
        "WHERE l.productId=? AND o.orderStatus IN ('Open','PartialShip') "
        "ORDER BY o.requestedDeliveryDate ASC",
        pProductId
    )
    for oid, cid, cname, req_d, com_d, q, v in so_rs:
        qf = float(q or 0)
        vf = float(v or 0)
        open_qty_total += qf
        open_rev_total += vf
        if len(open_orders) < 15:
            open_orders.append({
                "orderId": oid,
                "customerId": cid,
                "customerName": cname or cid,
                "requestedDeliveryDate": str(req_d or "")[:10],
                "committedDeliveryDate": str(com_d or "")[:10],
                "isLate": bool(req_d and com_d and str(com_d)[:10] > str(req_d)[:10]),
                "quantity": qf,
                "value": round(vf, 2),
            })

    return json.dumps({
        "basket": {
            "uid": pr[0], "name": pr[1], "category": pr[3], "family": pr[4],
        },
        "asOf": (pAsOf or "2026-12-11")[:10],
        "minDays": int(pMinDays if pMinDays is not None else 21),
        "maxPackableBaskets": max_baskets if max_baskets is not None else 0,
        "bottleneck": bottleneck,
        "openDemandQty": round(open_qty_total, 2),
        "openDemandValue": round(open_rev_total, 2),
        "components": components,
        "openOrders": open_orders,
    })
}

ClassMethod GetCatalog(pAsOf As %String = "2026-12-11", pMinDays As %Integer = 21) As %String [ Language = python ]
{
    import json, iris

    parts = []
    baskets = []
    rs = list(iris.sql.exec("SELECT uid, name, type, productCategory, productFamily FROM SC_Data.Product ORDER BY uid ASC"))

    open_demand = {}
    for pid, q, v in iris.sql.exec(
        "SELECT l.productId, SUM(l.quantity), SUM(l.value) "
        "FROM SC_Data.SalesOrderLine l JOIN SC_Data.SalesOrder o ON l.salesOrderId=o.uid "
        "WHERE o.orderStatus IN ('Open','PartialShip') GROUP BY l.productId"
    ):
        open_demand[pid] = (float(q or 0), float(v or 0))

    total_rev = {}
    for pid, v in iris.sql.exec("SELECT productId, SUM(value) FROM SC_Data.SalesOrderLine GROUP BY productId"):
        total_rev[pid] = round(float(v or 0), 2)

    for uid, name, ptype, cat, fam in rs:
        if ptype == "Part":
            lot = json.loads(iris.cls("ShelfWatch.Analytics.Planner").GetNextLot(uid, pAsOf, pMinDays))
            parts.append({
                "uid": uid,
                "name": name,
                "category": cat,
                "family": fam,
                "moistureSensitive": lot["product"]["moistureSensitive"],
                "summary": lot["summary"],
                "selectedLot": lot["selectedLot"],
                "skippedCount": len(lot["skippedLots"]),
            })
        else:
            bp = json.loads(iris.cls("ShelfWatch.Analytics.Planner").GetBasketPlan(uid, pAsOf, pMinDays))
            oq, ov = open_demand.get(uid, (0.0, 0.0))
            baskets.append({
                "uid": uid,
                "name": name,
                "category": cat,
                "family": fam,
                "maxPackableBaskets": bp["maxPackableBaskets"],
                "bottleneck": bp["bottleneck"],
                "openDemandQty": oq,
                "openDemandValue": round(ov, 2),
                "totalRevenue": total_rev.get(uid, 0.0),
            })

    return json.dumps({"parts": parts, "baskets": baskets})
}

ClassMethod GetSuppliers() As %String [ Language = python ]
{
    import datetime, json, iris

    sup_rows = list(iris.sql.exec("SELECT uid, name, type, status, primaryLocationId FROM SC_Data.Supplier ORDER BY uid ASC"))
    prod_names = {r[0]: r[1] for r in iris.sql.exec("SELECT uid, name FROM SC_Data.Product")}
    bom_baskets = {}
    for prod_id, item_id in iris.sql.exec("SELECT DISTINCT productId, itemId FROM SC_Data.BOM"):
        bom_baskets.setdefault(item_id, set()).add(prod_id)

    open_rev_by_basket = {}
    for pid, v in iris.sql.exec(
        "SELECT l.productId, SUM(l.value) FROM SC_Data.SalesOrderLine l "
        "JOIN SC_Data.SalesOrder o ON l.salesOrderId=o.uid "
        "WHERE o.orderStatus IN ('Open','PartialShip') GROUP BY l.productId"
    ):
        open_rev_by_basket[pid] = float(v or 0)

    # Which parts each supplier delivers (from PurchaseOrderLine)
    sup_parts = {}
    for sid, pid in iris.sql.exec(
        "SELECT DISTINCT po.supplierId, pol.productId "
        "FROM SC_Data.PurchaseOrderLine pol "
        "JOIN SC_Data.PurchaseOrder po ON pol.purchaseOrderId = po.uid"
    ):
        sup_parts.setdefault(sid, set()).add(pid)

    ship_rows = list(iris.sql.exec(
        "SELECT uid, supplierId, status, carrierId, actualShipDate, estimatedTimeOfArrival, "
        "deliveredDateTime, requestedTimeOfArrival, committedTimeOfArrival, transportMode, latestCoordinate "
        "FROM SC_Data.SupplyShipment"
    ))

    stats = {}
    for uid, sid, status, cid, ship_d, eta_d, dlv_d, req_d, com_d, mode, coord in ship_rows:
        st = stats.setdefault(sid, {
            "onTime": 0, "late": 0, "lateDaysList": [],
            "inTransit": 0, "delayedInTransit": 0, "inTransitList": []
        })
        dlv = str(dlv_d or "")[:10]
        req = str(req_d or "")[:10]
        com = str(com_d or "")[:10]
        eta = str(eta_d or "")[:10]
        ref = req or com
        if dlv:
            if ref and dlv <= ref:
                st["onTime"] += 1
            else:
                st["late"] += 1
                if ref:
                    delta = (datetime.date.fromisoformat(dlv) - datetime.date.fromisoformat(ref)).days
                    st["lateDaysList"].append(delta)
        else:
            st["inTransit"] += 1
            is_delayed = bool(ref and eta and eta > ref)
            if is_delayed:
                st["delayedInTransit"] += 1
            st["inTransitList"].append({
                "uid": uid,
                "carrierId": cid,
                "status": status,
                "shipDate": str(ship_d or "")[:10],
                "eta": eta,
                "requestedDate": req,
                "committedDate": com,
                "delayed": is_delayed,
                "delayDays": (datetime.date.fromisoformat(eta) - datetime.date.fromisoformat(ref)).days if (eta and ref) else 0,
                "transportMode": mode or "Road",
                "latestCoordinate": coord or "",
            })

    out = []
    for uid, name, stype, status, ploc in sup_rows:
        s = stats.get(uid, {"onTime": 0, "late": 0, "lateDaysList": [], "inTransit": 0, "delayedInTransit": 0, "inTransitList": []})
        tot = s["onTime"] + s["late"]
        otd = round(100.0 * s["onTime"] / tot, 1) if tot > 0 else 0.0
        avg_late = round(sum(s["lateDaysList"]) / len(s["lateDaysList"]), 1) if s["lateDaysList"] else 0.0
        parts = sorted(sup_parts.get(uid, set()))
        baskets = set()
        for p in parts:
            baskets |= bom_baskets.get(p, set())
        exposed_rev = round(sum(open_rev_by_basket.get(b, 0.0) for b in baskets), 2)
        in_transit_sorted = sorted(s["inTransitList"], key=lambda x: (-int(x["delayed"]), -x["delayDays"]))

        out.append({
            "uid": uid,
            "name": name,
            "tier": stype,
            "status": status,
            "onTimeCount": s["onTime"],
            "lateCount": s["late"],
            "deliveredTotal": tot,
            "onTimeRate": otd,
            "avgDaysLate": avg_late,
            "inTransitCount": s["inTransit"],
            "delayedInTransitCount": s["delayedInTransit"],
            "suppliedParts": [{"uid": p, "name": prod_names.get(p, p)} for p in parts],
            "impactedBaskets": [{"uid": b, "name": prod_names.get(b, b)} for b in sorted(baskets)],
            "exposedOpenRevenue": exposed_rev,
            "inTransitShipments": in_transit_sorted[:6],
        })

    out.sort(key=lambda x: x["onTimeRate"])
    return json.dumps({"suppliers": out})
}

ClassMethod GetHumidityStatus() As %String [ Language = python ]
{
    import json, iris

    readings = []
    rs = iris.sql.exec(
        "SELECT uid, locationId, recordedAt, temperatureC, humidityPct, dewPointC, riskLevel, source "
        "FROM SC_Data.WeatherReading ORDER BY recordedAt ASC, ID ASC"
    )
    for uid, loc, rec, temp, hum, dew, risk, src in rs:
        readings.append({
            "uid": uid,
            "locationId": loc,
            "recordedAt": str(rec or "")[:19],
            "temperatureC": round(float(temp or 0), 1),
            "humidityPct": round(float(hum or 0), 1),
            "dewPointC": round(float(dew or 0), 1),
            "riskLevel": risk,
            "source": src,
        })

    latest = readings[-1] if readings else None
    sens_map = json.loads(iris.cls("ShelfWatch.Analytics.Planner").MoistureSensitivityMap())
    prod_names = {r[0]: (r[1], r[2]) for r in iris.sql.exec("SELECT uid, name, productCategory FROM SC_Data.Product WHERE type='Part'")}
    inv_qty = {}
    for pid, q in iris.sql.exec(
        "SELECT productId, SUM(quantity) FROM SC_Data.ProductInventory WHERE quantity > 0 AND expirationDate >= '2026-12-11' GROUP BY productId"
    ):
        inv_qty[pid] = float(q or 0)

    exposed_parts = []
    for pid, info in sens_map.items():
        pname, pcat = prod_names.get(pid, (pid, ""))
        exposed_parts.append({
            "productId": pid,
            "name": pname,
            "category": pcat,
            "sensitivity": info["factor"],
            "reason": info["reason"],
            "onHandQty": inv_qty.get(pid, 0.0),
        })

    hum_issues = []
    irs = iris.sql.exec(
        "SELECT uid, description, status, severity, urgency, source, recordCreatedTime, closeTime, resolutionNote "
        "FROM SC_Data.Issue WHERE issueCategory='HumidityRisk' ORDER BY recordCreatedTime DESC, ID DESC"
    )
    for uid, desc, st, sev, urg, src, ctime, cltime, rnote in irs:
        hum_issues.append({
            "uid": uid, "description": desc, "status": st,
            "severity": sev, "urgency": urg, "source": src,
            "createdAt": str(ctime or "")[:19],
            "closedAt": str(cltime or "")[:19],
            "resolutionNote": rnote or "",
        })

    return json.dumps({
        "location": {
            "uid": "LOC-WARE-001",
            "name": "CrunchCo Distribution Center",
            "city": "Harrisburg, PA",
            "coordinates": "40.264070, -76.795410",
            "watchThresholdPct": 60.0,
            "warningThresholdPct": 65.0,
        },
        "latest": latest,
        "series": readings,
        "exposedParts": exposed_parts,
        "humidityIssues": hum_issues,
    })
}

ClassMethod IngestHumidity(pMode As %String = "live", pHumidityPct As %Numeric = 78) As %String
{
    if pMode = "reset" {
        quit ..ResetHumidity()
    }
    set sc = ##class(Ens.Director).CreateBusinessService("ShelfWatch Weather Poll", .svc)
    if $$$ISOK(sc) && $ISOBJECT(svc) {
        set req = ##class(%DynamicObject).%New()
        set req.mode = pMode
        set req.humidityPct = +pHumidityPct
        set sc2 = svc.ProcessInput(req, .resp)
        if $$$ISOK(sc2) && $ISOBJECT(resp) && (resp.%IsA("Ens.StringContainer")) {
            quit resp.StringValue
        }
    }
    // Direct fallback if production service unavailable
    set payloadJson = ##class(ShelfWatch.Interop.WeatherPollService).FetchWeatherPayload(pMode, pHumidityPct)
    set p = ##class(%DynamicAbstractObject).%FromJSON(payloadJson)
    quit ##class(ShelfWatch.Interop.HumidityAlertProcess).PersistAndEvaluate(p.uid, p.locationId, p.recordedAt, p.temperatureC, p.humidityPct, p.dewPointC, p.riskLevel, p.source)
}

ClassMethod ResetHumidity() As %String [ Language = python ]
{
    import json, iris
    for sql in (
        "DELETE FROM SC_Data.WeatherReading WHERE source <> 'HistoricalSensor'",
        "DELETE FROM SC_Data.Issue WHERE issueCategory = 'HumidityRisk'",
    ):
        try:
            iris.sql.exec(sql)
        except Exception:
            pass
    for cube in ("ShelfWatchHumidityCube", "IssueCube"):
        try:
            iris.cls("%DeepSee.Utils")._BuildCube(cube, 1, 0)
        except Exception:
            pass
    return json.dumps({"reset": True, "message": "Restored baseline HistoricalSensor readings and cleared HumidityRisk test issues."})
}

ClassMethod GetIssues() As %String [ Language = python ]
{
    import json, iris
    rows = []
    rs = iris.sql.exec(
        "SELECT uid, description, issueCategory, issueRegion, triggerType, triggerObjectId, "
        "impactedObjectType, impactedObjectId, severity, urgency, status, source, "
        "recordCreatedTime, closeTime, resolutionUser, resolutionType, resolutionNote, issueData "
        "FROM SC_Data.Issue ORDER BY CASE WHEN status='open' THEN 0 ELSE 1 END, severity DESC, ID DESC"
    )
    for r in rs:
        rows.append({
            "uid": r[0], "description": r[1], "issueCategory": r[2], "issueRegion": r[3],
            "triggerType": r[4], "triggerObjectId": r[5],
            "impactedObjectType": r[6], "impactedObjectId": r[7],
            "severity": r[8], "urgency": r[9], "status": r[10], "source": r[11],
            "createdAt": str(r[12] or "")[:19],
            "closedAt": str(r[13] or "")[:19],
            "resolutionUser": r[14] or "",
            "resolutionType": r[15] or "",
            "resolutionNote": r[16] or "",
            "issueData": r[17] or "",
        })
    return json.dumps({"issues": rows})
}

ClassMethod ResolveIssue(pUid As %String, pNote As %String = "Resolved by warehouse manager", pResolutionType As %String = "manual") As %String [ Language = python ]
{
    import datetime, json, iris

    rows = list(iris.sql.exec("SELECT ID, status FROM SC_Data.Issue WHERE uid=?", pUid))
    if not rows:
        return json.dumps({"error": f"Issue not found: {pUid}"})
    now_str = datetime.datetime.utcnow().strftime("%Y-%m-%d %H:%M:%S")
    rtype = pResolutionType if pResolutionType in ("manual", "bpl", "noLongerValid") else "manual"
    iris.sql.exec(
        "UPDATE SC_Data.Issue SET status='closed', closeTime=?, resolutionUser='Sam (Warehouse Mgr)', "
        "resolutionType=?, resolutionNote=? WHERE uid=?",
        now_str, rtype, pNote or "Resolved by warehouse manager", pUid
    )
    try:
        iris.cls("%DeepSee.Utils")._BuildCube("IssueCube", 1, 0)
    except Exception:
        pass
    return json.dumps({"uid": pUid, "status": "closed", "closedAt": now_str, "resolutionType": rtype})
}

ClassMethod GetKpis() As %String [ Language = python ]
{
    import base64, json, urllib.request, urllib.parse, iris

    auth = base64.b64encode(b"SuperUser:SYS").decode()
    base_url = "http://localhost:52773/api/SC/scbi/v1"

    def api_get(path):
        req = urllib.request.Request(base_url + path, headers={"Authorization": f"Basic {auth}", "Accept": "application/json"})
        with urllib.request.urlopen(req, timeout=10) as resp:
            return json.loads(resp.read().decode())

    try:
        defs = api_get("/kpi/definitions")
        if not isinstance(defs, list):
            defs = []
    except Exception as e:
        return json.dumps({"kpis": [], "error": str(e)})

    out = []
    for d in defs:
        name = d.get("name", "")
        spec = d.get("deepseeKpiSpec", {})
        dims = spec.get("kpiDimensions") or []
        val_data = None
        try:
            q = ""
            if dims:
                q = "?expandDimension=" + urllib.parse.quote(dims[0]["name"])
            val_data = api_get(f"/kpi/values/{urllib.parse.quote(name)}{q}")
        except Exception as e:
            val_data = {"error": str(e)}
        out.append({
            "name": name,
            "label": d.get("label", name),
            "description": d.get("description", ""),
            "cube": spec.get("cube", ""),
            "valueType": spec.get("valueType", "raw"),
            "measure": spec.get("kpiMeasure", "%COUNT"),
            "issueKpi": bool(d.get("issueKpi")),
            "watchingThreshold": d.get("watchingThreshold"),
            "warningThreshold": d.get("warningThreshold"),
            "values": (val_data or {}).get("values", []),
            "rawResponse": val_data,
        })
    return json.dumps({"kpis": out})
}

ClassMethod GetMorningBrief(pAsOf As %String = "2026-12-11", pMinDays As %Integer = 21) As %String [ Language = python ]
{
    import json, iris

    as_of = (pAsOf or "2026-12-11")[:10]
    min_days = int(pMinDays if pMinDays is not None else 21)

    catalog = json.loads(iris.cls("ShelfWatch.Analytics.Planner").GetCatalog(as_of, min_days))
    sup_data = json.loads(iris.cls("ShelfWatch.Analytics.Planner").GetSuppliers())
    hum_data = json.loads(iris.cls("ShelfWatch.Analytics.Planner").GetHumidityStatus())
    iss_data = json.loads(iris.cls("ShelfWatch.Analytics.Planner").GetIssues())
    kpi_data = json.loads(iris.cls("ShelfWatch.Analytics.Planner").GetKpis())

    total_qty = sum(p["summary"]["totalQty"] for p in catalog["parts"])
    exp_soon_qty = sum(p["summary"]["expiringSoonQty"] for p in catalog["parts"])
    expired_qty = sum(p["summary"]["expiredQty"] for p in catalog["parts"])
    shippable_qty = sum(p["summary"]["shippableQty"] for p in catalog["parts"])
    at_risk_pct = round(100.0 * (exp_soon_qty + expired_qty) / total_qty, 1) if total_qty > 0 else 0.0

    # Sales order stats
    so_open_total = list(iris.sql.exec("SELECT COUNT(*) FROM SC_Data.SalesOrder WHERE orderStatus='Open'"))[0][0]
    so_open_late = list(iris.sql.exec(
        "SELECT COUNT(*) FROM SC_Data.SalesOrder "
        "WHERE orderStatus='Open' AND committedDeliveryDate > requestedDeliveryDate"
    ))[0][0]
    so_open_val = list(iris.sql.exec(
        "SELECT COALESCE(SUM(orderValue),0) FROM SC_Data.SalesOrder "
        "WHERE orderStatus='Open' AND committedDeliveryDate > requestedDeliveryDate"
    ))[0][0]

    # Top late open orders for action queue
    late_orders = []
    for oid, cid, cname, val, req_d, com_d in iris.sql.exec(
        "SELECT TOP 8 o.uid, o.customerId, c.name, o.orderValue, o.requestedDeliveryDate, o.committedDeliveryDate "
        "FROM SC_Data.SalesOrder o LEFT JOIN SC_Data.Customer c ON o.customerId = c.uid "
        "WHERE o.orderStatus='Open' AND o.committedDeliveryDate > o.requestedDeliveryDate "
        "ORDER BY o.orderValue DESC, o.requestedDeliveryDate ASC"
    ):
        late_orders.append({
            "uid": oid,
            "customerId": cid,
            "customerName": cname or cid,
            "orderValue": round(float(val or 0), 2),
            "requestedDeliveryDate": str(req_d or "")[:10],
            "committedDeliveryDate": str(com_d or "")[:10],
        })

    # Revenue by product sorted desc
    rev_by_prod = sorted(
        [
            {"uid": b["uid"], "name": b["name"], "family": b["family"], "revenue": b["totalRevenue"], "openDemandValue": b["openDemandValue"], "maxPackableBaskets": b["maxPackableBaskets"]}
            for b in catalog["baskets"]
        ],
        key=lambda x: -x["revenue"],
    )
    total_revenue = round(sum(r["revenue"] for r in rev_by_prod), 2)

    # Priority actions for Sam's Monday morning
    actions = []
    latest_hum = hum_data.get("latest") or {"humidityPct": 0, "riskLevel": "NORMAL"}
    if latest_hum["humidityPct"] >= 65.0:
        actions.append({
            "priority": 1,
            "severity": "critical",
            "category": "Humidity",
            "title": f"Harrisburg warehouse at {latest_hum['humidityPct']}% RH — candy & cookies at spoilage risk",
            "detail": "Run Zone-B dehumidifiers and prioritize FEFO dispatch for Candy Canes (PART001) & Cookies (PART003/004/006).",
            "targetView": "humidity",
        })
    elif latest_hum["humidityPct"] >= 60.0:
        actions.append({
            "priority": 2,
            "severity": "warning",
            "category": "Humidity",
            "title": f"Harrisburg humidity climbing ({latest_hum['humidityPct']}% RH — WATCH)",
            "detail": "Approaching 65% threshold; inspect soft-cookie & peppermint seals ahead of winter front.",
            "targetView": "humidity",
        })

    worst_sups = [s for s in sup_data["suppliers"] if s["onTimeRate"] < 75.0]
    for s in worst_sups[:2]:
        bnames = ", ".join(b["uid"] for b in s["impactedBaskets"][:3])
        actions.append({
            "priority": 1 if s["onTimeRate"] < 62.0 else 2,
            "severity": "critical" if s["onTimeRate"] < 62.0 else "warning",
            "category": "Supplier",
            "title": f"{s['name']} ({s['uid']}) at {s['onTimeRate']}% on-time ({s['delayedInTransitCount']} delayed in transit)",
            "detail": f"Impacts {bnames} — ${s['exposedOpenRevenue']:,.0f} in open customer orders exposed.",
            "targetView": "suppliers",
        })

    tight_baskets = sorted(catalog["baskets"], key=lambda b: b["maxPackableBaskets"])[:2]
    for b in tight_baskets:
        bn = b.get("bottleneck") or {}
        actions.append({
            "priority": 2,
            "severity": "warning" if b["maxPackableBaskets"] < 200 else "info",
            "category": "FEFO",
            "title": f"{b['name']} ({b['uid']}) limited to {b['maxPackableBaskets']} packable baskets",
            "detail": f"Bottleneck: {bn.get('itemId','')} ({bn.get('name','')}) has {bn.get('shippableQty',0):.0f} shippable units after 21-day cutoff.",
            "targetView": "fefo",
        })

    return json.dumps({
        "snapshotDate": as_of,
        "minShelfLifeDays": min_days,
        "headline": {
            "totalInventoryQty": round(total_qty, 0),
            "shippableQty": round(shippable_qty, 0),
            "expiringSoonQty": round(exp_soon_qty, 0),
            "expiredQty": round(expired_qty, 0),
            "atRiskInventoryPct": at_risk_pct,
            "openSalesOrders": int(so_open_total),
            "lateOpenSalesOrders": int(so_open_late),
            "lateOpenOrdersValue": round(float(so_open_val), 2),
            "totalBasketRevenue": total_revenue,
            "currentHumidityPct": latest_hum["humidityPct"],
            "humidityRiskLevel": latest_hum["riskLevel"],
            "openIssuesCount": sum(1 for i in iss_data["issues"] if i["status"] == "open"),
        },
        "priorityActions": actions,
        "revenueByProduct": rev_by_prod,
        "supplierRankings": sup_data["suppliers"],
        "lateOpenOrders": late_orders,
        "openIssues": [i for i in iss_data["issues"] if i["status"] == "open"],
        "scoKpis": kpi_data.get("kpis", []),
    })
}

}
