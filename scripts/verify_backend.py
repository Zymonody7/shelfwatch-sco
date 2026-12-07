#!/usr/bin/env python3
"""End-to-end backend verification suite for ShelfWatch on SCO 2026.1-1.7.3."""

import base64
import json
import sys
import urllib.error
import urllib.parse
import urllib.request

BASE = "http://localhost:52773"
AUTH = base64.b64encode(b"SuperUser:SYS").decode()


def req_json(method, path, payload=None, auth=False):
    headers = {"Accept": "application/json"}
    if auth:
        headers["Authorization"] = f"Basic {AUTH}"
    data = None
    if payload is not None:
        data = json.dumps(payload).encode()
        headers["Content-Type"] = "application/json"
    req = urllib.request.Request(BASE + path, data=data, headers=headers, method=method)
    try:
        with urllib.request.urlopen(req, timeout=20) as resp:
            return resp.status, json.loads(resp.read().decode())
    except urllib.error.HTTPError as e:
        raw = e.read().decode()
        try:
            body = json.loads(raw)
        except Exception:
            body = {"raw": raw}
        return e.code, body


def check(name, cond, detail=""):
    tag = "PASS" if cond else "FAIL"
    print(f"[{tag}] {name}" + (f" — {detail}" if detail else ""))
    if not cond:
        raise AssertionError(f"{name}: {detail}")


def main():
    # 1. Health & Table Counts
    st, health = req_json("GET", "/api/shelfwatch/v1/health")
    check("GET /api/shelfwatch/v1/health", st == 200 and health.get("ok") is True, str(health))
    tc = health["tableCounts"]
    expected = {
        "Product": 24, "BOM": 39, "ProductInventory": 120,
        "SupplyShipment": 1777, "SalesOrder": 3620, "SalesOrderLine": 7161,
    }
    for t, n in expected.items():
        check(f"Table {t} count", tc.get(t) == n, f"got {tc.get(t)}, want {n}")
    check("Table WeatherReading >= 48", tc.get("WeatherReading", 0) >= 48, f"got {tc.get('WeatherReading')}")

    # 2. Native SCO Business KPIs
    st, k1 = req_json("GET", "/api/SC/scbi/v1/kpi/values/SupplierOnTimeDelivery?expandDimension=supplier", auth=True)
    check("KPI SupplierOnTimeDelivery", st == 200 and len(k1.get("values", [])) == 6, str(k1))
    by_sup = {v["label"]: v["value"] for v in k1["values"]}
    check("SUP-0005 OTD ~60%", 58 <= by_sup.get("Prairie Crunch Snacks", 0) <= 61, str(by_sup))
    check("SUP-0002 OTD ~64%", 62 <= by_sup.get("Golden Oven Bakery", 0) <= 65, str(by_sup))

    st, k2 = req_json("GET", "/api/SC/scbi/v1/kpi/values/ExpiringInventoryPct", auth=True)
    v2 = (k2.get("values") or [{}])[0]
    det2 = v2.get("details") or {}
    check(
        "KPI ExpiringInventoryPct",
        st == 200 and det2.get("rawValue") == 69660 and det2.get("baseValue") == 122783,
        str(k2),
    )

    st, k3 = req_json("GET", "/api/SC/scbi/v1/kpi/values/LateOpenSalesOrders", auth=True)
    v3 = (k3.get("values") or [{}])[0].get("value", 0)
    check("KPI LateOpenSalesOrders", st == 200 and v3 >= 1, str(k3))

    st, k4 = req_json("GET", "/api/SC/scbi/v1/kpi/values/TotalRevenueByProduct?expandDimension=productName", auth=True)
    check("KPI TotalRevenueByProduct", st == 200 and len(k4.get("values", [])) == 8, str(k4))
    by_prod = {v["label"]: v["value"] for v in k4["values"]}
    check(
        "Winter Wonderland Grand Basket revenue == 79641.15",
        abs(by_prod.get("Winter Wonderland Grand Basket", 0) - 79641.15) < 0.05,
        str(by_prod),
    )

    st, k5 = req_json("GET", "/api/SC/scbi/v1/kpi/values/WarehouseHumidityAlert", auth=True)
    v5 = (k5.get("values") or [{}])[0].get("value")
    check("KPI WarehouseHumidityAlert == 61.9", st == 200 and v5 == 61.9, str(k5))

    # 3. Next-Expiring Lot FEFO API
    st, p1 = req_json("GET", "/api/shelfwatch/v1/lots/next/PART001")
    check(
        "FEFO PART001 skips qty=0 and picks 2028-01-14",
        st == 200 and p1.get("selectedLot") and p1["selectedLot"]["expirationDate"].startswith("2028-01-14"),
        str(p1.get("selectedLot")),
    )
    check("FEFO PART001 skipped OUT_OF_STOCK", any(s["skipReason"] == "OUT_OF_STOCK" for s in p1["skippedLots"]), str(p1["skippedLots"]))

    st, p4 = req_json("GET", "/api/shelfwatch/v1/lots/next/PART004")
    sel4 = p4.get("selectedLot") or {}
    check(
        "FEFO PART004 skips expired+21d and picks >2027-01-01",
        st == 200 and sel4.get("expirationDate", "")[:10] > "2027-01-01"
        and p4["summary"]["expiredQty"] == 320 and p4["summary"]["expiringSoonQty"] == 160,
        f"sel={sel4.get('expirationDate')} sum={p4.get('summary')}",
    )

    # 4. BOM Basket Plan
    st, b4 = req_json("GET", "/api/shelfwatch/v1/lots/basket/PROD004")
    check(
        "BOM PROD004 maxPackableBaskets==70 & bottleneck PART001",
        st == 200 and b4.get("maxPackableBaskets") == 70 and (b4.get("bottleneck") or {}).get("itemId") == "PART001",
        f"max={b4.get('maxPackableBaskets')} bn={b4.get('bottleneck')}",
    )

    # 5. Suppliers
    st, sups = req_json("GET", "/api/shelfwatch/v1/suppliers")
    slist = sups.get("suppliers", [])
    check(
        "Suppliers sorted worst-first (SUP-0005=59.6%, SUP-0002=63.7%)",
        st == 200 and len(slist) == 6 and slist[0]["uid"] == "SUP-0005" and slist[1]["uid"] == "SUP-0002",
        f"top2={[(s['uid'], s['onTimeRate']) for s in slist[:2]]}",
    )

    # 6. Morning Brief
    st, brief = req_json("GET", "/api/shelfwatch/v1/brief")
    check(
        "Morning Brief structure",
        st == 200 and brief.get("headline") and brief.get("priorityActions") and brief.get("revenueByProduct") and brief.get("scoKpis"),
        f"actions={len(brief.get('priorityActions', []))}",
    )

    # 7. Humidity Interop + SCO Issue Lifecycle
    st, storm = req_json("POST", "/api/shelfwatch/v1/humidity/ingest", {"mode": "storm", "humidityPct": 78})
    issue_uid = storm.get("issueUid")
    check(
        "Humidity Storm creates SCO issue",
        st == 200 and storm.get("issueCreated") is True and bool(issue_uid),
        str(storm),
    )

    st, native_iss = req_json("GET", f"/api/SC/scdata/v1/issues/{urllib.parse.quote(issue_uid)}", auth=True)
    check(
        "Native SCO /scdata/v1/issues returns open issue",
        st == 200 and native_iss.get("status") == "open",
        str(native_iss),
    )

    st, k5_storm = req_json("GET", "/api/SC/scbi/v1/kpi/values/WarehouseHumidityAlert", auth=True)
    v5_storm = (k5_storm.get("values") or [{}])[0].get("value")
    check("WarehouseHumidityAlert jumps to 78", st == 200 and v5_storm == 78, str(k5_storm))

    st, res_iss = req_json(
        "POST",
        f"/api/shelfwatch/v1/issues/{urllib.parse.quote(issue_uid)}/resolve",
        {"note": "Dehumidifier activated in Zone B", "resolutionType": "manual"},
    )
    check("Resolve SCO issue -> closed", st == 200 and res_iss.get("status") == "closed", str(res_iss))

    st, live = req_json("POST", "/api/shelfwatch/v1/humidity/ingest", {"mode": "live"})
    check("Live Open-Meteo humidity ingest", st == 200 and live.get("source") in ("OpenMeteoLive", "LiveFallback"), str(live))

    st, rst = req_json("POST", "/api/shelfwatch/v1/humidity/ingest", {"mode": "reset"})
    check("Reset humidity baseline", st == 200 and rst.get("reset") is True, str(rst))

    st, k5_rst = req_json("GET", "/api/SC/scbi/v1/kpi/values/WarehouseHumidityAlert", auth=True)
    v5_rst = (k5_rst.get("values") or [{}])[0].get("value")
    check("WarehouseHumidityAlert restored to 61.9", st == 200 and v5_rst == 61.9, str(k5_rst))

    # 8. Idea DPI-I-282: IRIS BI PDF Report Builder (full + custom subset)
    for label, payload, min_bytes in [
        ("PDF full 6-widget report", {"title": "CrunchCo Monday Morning Dispatch", "widgets": ["kpis", "actions", "revenue", "suppliers", "humidity", "fefo"]}, 3000),
        ("PDF custom 2-widget subset", {"title": "Executive Revenue Brief", "widgets": ["revenue", "suppliers"]}, 1500),
    ]:
        req = urllib.request.Request(
            BASE + "/api/shelfwatch/v1/reports/pdf",
            data=json.dumps(payload).encode(),
            headers={"Content-Type": "application/json", "Accept": "application/pdf"},
            method="POST",
        )
        with urllib.request.urlopen(req, timeout=20) as resp:
            raw_pdf = resp.read()
            ctype = resp.headers.get("Content-Type", "")
            check(
                label,
                resp.status == 200 and "application/pdf" in ctype and raw_pdf.startswith(b"%PDF-1.4") and len(raw_pdf) >= min_bytes,
                f"status={resp.status} ctype={ctype} bytes={len(raw_pdf)}",
            )

    print("\nALL BACKEND VERIFICATION CHECKS PASSED!")


if __name__ == "__main__":
    try:
        main()
    except Exception as exc:
        print(f"\nVERIFICATION FAILED: {exc}", file=sys.stderr)
        sys.exit(1)
