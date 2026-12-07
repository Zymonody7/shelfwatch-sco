/// Embedded Python PDF 1.4 report builder implementing InterSystems Idea DPI-I-282 (PDF reports for IRIS BI)
Class ShelfWatch.Analytics.PdfReport Extends %RegisteredObject
{

ClassMethod GeneratePdfBase64(pTitle As %String = "CrunchCo Monday Morning Dispatch", pWidgetsCsv As %String = "kpis,actions,revenue,suppliers,humidity,fefo", pAsOf As %String = "2026-12-11", pMinDays As %Integer = 21) As %String [ Language = python ]
{
    import base64, datetime, json, iris

    title = (pTitle or "CrunchCo Monday Morning Dispatch").strip()
    as_of = (pAsOf or "2026-12-11")[:10]
    min_days = int(pMinDays if pMinDays is not None else 21)
    valid_widgets = ("kpis", "actions", "revenue", "suppliers", "humidity", "fefo")
    requested = [w.strip().lower() for w in (pWidgetsCsv or "").split(",") if w.strip().lower() in valid_widgets]
    if not requested:
        requested = list(valid_widgets)

    brief = json.loads(iris.cls("ShelfWatch.Analytics.Planner").GetMorningBrief(as_of, min_days))
    hum = json.loads(iris.cls("ShelfWatch.Analytics.Planner").GetHumidityStatus())
    catalog = json.loads(iris.cls("ShelfWatch.Analytics.Planner").GetCatalog(as_of, min_days))

    def pdf_esc(s: str) -> str:
        txt = "".join(ch if 32 <= ord(ch) <= 126 else "-" for ch in str(s))
        return txt.replace("\\", "\\\\").replace("(", "\\(").replace(")", "\\)")

    # US Letter 612 x 792 pt
    PAGE_W, PAGE_H = 612, 792
    LEFT, RIGHT = 42, 570
    TOP_Y, BOT_Y = 740, 56

    class PdfCanvas:
        def __init__(self, doc_title: str, sub_date: str):
            self.pages = []
            self.cmds = []
            self.y = TOP_Y
            self.doc_title = doc_title
            self.sub_date = sub_date
            self._start_page(first=True)

        def _start_page(self, first: bool = False):
            self.cmds = []
            # Warm archival top banner on page 1
            if first:
                self.rect(0, PAGE_H - 92, PAGE_W, 92, fill=(0.965, 0.957, 0.937))
                self.line(0, PAGE_H - 92, PAGE_W, PAGE_H - 92, color=(0.898, 0.878, 0.835), lw=1)
                self.text(LEFT, PAGE_H - 30, "SHELFWATCH · INTERSYSTEMS SCO 2026.1 · IRIS BI REPORT (IDEA DPI-I-282)", font="F3", size=8, color=(0.36, 0.38, 0.42))
                self.text(LEFT, PAGE_H - 54, self.doc_title[:62], font="F2", size=19, color=(0.086, 0.094, 0.114))
                self.text(LEFT, PAGE_H - 74, f"CrunchCo Distribution (LOC-WARE-001, Harrisburg PA)  |  Snapshot: {self.sub_date}  |  Buffer: {min_days}d", font="F1", size=9, color=(0.36, 0.38, 0.42))
                self.y = PAGE_H - 114
            else:
                self.text(LEFT, PAGE_H - 34, f"{self.doc_title[:55]}  (continued)", font="F3", size=8, color=(0.36, 0.38, 0.42))
                self.line(LEFT, PAGE_H - 42, RIGHT, PAGE_H - 42, color=(0.898, 0.878, 0.835), lw=0.7)
                self.y = PAGE_H - 64

        def new_page(self):
            self.pages.append("\n".join(self.cmds))
            self._start_page(first=False)

        def ensure(self, needed: float):
            if self.y - needed < BOT_Y:
                self.new_page()

        def rect(self, x, y, w, h, fill=None, stroke=None, lw=0.75):
            parts = ["q"]
            if fill:
                parts.append(f"{fill[0]:.3f} {fill[1]:.3f} {fill[2]:.3f} rg")
            if stroke:
                parts.append(f"{stroke[0]:.3f} {stroke[1]:.3f} {stroke[2]:.3f} RG {lw:.2f} w")
            op = "B" if (fill and stroke) else ("f" if fill else "S")
            parts.append(f"{x:.1f} {y:.1f} {w:.1f} {h:.1f} re {op} Q")
            self.cmds.append(" ".join(parts))

        def line(self, x1, y1, x2, y2, color=(0.85, 0.83, 0.78), lw=0.75):
            self.cmds.append(f"q {color[0]:.3f} {color[1]:.3f} {color[2]:.3f} RG {lw:.2f} w {x1:.1f} {y1:.1f} m {x2:.1f} {y2:.1f} l S Q")

        def text(self, x, y, txt, font="F1", size=10, color=(0.086, 0.094, 0.114)):
            self.cmds.append(f"BT /{font} {size} Tf {color[0]:.3f} {color[1]:.3f} {color[2]:.3f} rg 1 0 0 1 {x:.1f} {y:.1f} Tm ({pdf_esc(txt)}) Tj ET")

        def section_header(self, label: str, tag: str = ""):
            self.ensure(44)
            self.rect(LEFT, self.y - 18, RIGHT - LEFT, 22, fill=(0.937, 0.925, 0.894))
            self.text(LEFT + 8, self.y - 11, label, font="F2", size=10.5, color=(0.086, 0.094, 0.114))
            if tag:
                self.text(RIGHT - 150, self.y - 11, tag[:28], font="F3", size=8, color=(0.36, 0.38, 0.42))
            self.y -= 30

        def finish_bytes(self) -> bytes:
            self.pages.append("\n".join(self.cmds))
            n_pages = len(self.pages)
            gen_at = datetime.datetime.utcnow().strftime("%Y-%m-%d %H:%M UTC")
            # Append page footers
            final_streams = []
            for idx, body in enumerate(self.pages, start=1):
                footer = (
                    f"q 0.898 0.878 0.835 RG 0.6 w {LEFT} 38 m {RIGHT} 38 l S Q\n"
                    f"BT /F3 7.5 Tf 0.36 0.38 0.42 rg 1 0 0 1 {LEFT} 26 Tm ({pdf_esc(f'ShelfWatch IRIS BI PDF Export (Idea DPI-I-282)  |  Generated {gen_at}')}) Tj ET\n"
                    f"BT /F3 7.5 Tf 0.36 0.38 0.42 rg 1 0 0 1 {RIGHT - 55} 26 Tm ({pdf_esc(f'Page {idx} / {n_pages}')}) Tj ET"
                )
                final_streams.append((body + "\n" + footer).encode("latin-1", "replace"))

            # Assemble PDF 1.4 objects
            objs = []
            # 1: Catalog, 2: Pages, 3..5: Fonts
            objs.append(b"1 0 obj << /Type /Catalog /Pages 2 0 R >> endobj\n")
            kids_refs = " ".join(f"{6 + i * 2} 0 R" for i in range(n_pages))
            objs.append(f"2 0 obj << /Type /Pages /Kids [{kids_refs}] /Count {n_pages} >> endobj\n".encode())
            objs.append(b"3 0 obj << /Type /Font /Subtype /Type1 /BaseFont /Helvetica >> endobj\n")
            objs.append(b"4 0 obj << /Type /Font /Subtype /Type1 /BaseFont /Helvetica-Bold >> endobj\n")
            objs.append(b"5 0 obj << /Type /Font /Subtype /Type1 /BaseFont /Courier >> endobj\n")

            for i, stream in enumerate(final_streams):
                page_id = 6 + i * 2
                cont_id = 7 + i * 2
                page_obj = (
                    f"{page_id} 0 obj << /Type /Page /Parent 2 0 R "
                    f"/MediaBox [0 0 {PAGE_W} {PAGE_H}] "
                    f"/Resources << /Font << /F1 3 0 R /F2 4 0 R /F3 5 0 R >> >> "
                    f"/Contents {cont_id} 0 R >> endobj\n"
                ).encode()
                cont_obj = (
                    f"{cont_id} 0 obj << /Length {len(stream)} >> stream\n".encode()
                    + stream
                    + b"\nendstream endobj\n"
                )
                objs.append(page_obj)
                objs.append(cont_obj)

            out = bytearray(b"%PDF-1.4\n%\xe2\xe3\xcf\xd3\n")
            offsets = [0]
            for o in objs:
                offsets.append(len(out))
                out.extend(o)

            xref_pos = len(out)
            out.extend(f"xref\n0 {len(offsets)}\n".encode())
            out.extend(b"0000000000 65535 f \n")
            for off in offsets[1:]:
                out.extend(f"{off:010d} 00000 n \n".encode())
            out.extend(
                f"trailer << /Size {len(offsets)} /Root 1 0 R >>\nstartxref\n{xref_pos}\n%%EOF\n".encode()
            )
            return bytes(out)

    c = PdfCanvas(title, as_of)
    hl = brief["headline"]

    for w in requested:
        if w == "kpis":
            c.section_header("1. Executive Warehouse Snapshot & Native SCO Business KPIs", "/api/SC/scbi/v1")
            c.ensure(62)
            cards = [
                ("AT-RISK INVENTORY", f"{hl['atRiskInventoryPct']}%", f"{int(hl['expiredQty'] + hl['expiringSoonQty']):,} / {int(hl['totalInventoryQty']):,} units"),
                ("LATE OPEN ORDERS", f"{hl['lateOpenSalesOrders']}", f"of {hl['openSalesOrders']} open (${hl['lateOpenOrdersValue']:,.0f})"),
                ("HARRISBURG HUMIDITY", f"{hl['currentHumidityPct']:.1f}% RH", f"Status: {hl['humidityRiskLevel']}"),
                ("BASKET REVENUE", f"${hl['totalBasketRevenue']:,.0f}", "8 active gift baskets"),
            ]
            cw = (RIGHT - LEFT - 18) / 4.0
            for idx, (lbl, big, sub) in enumerate(cards):
                x0 = LEFT + idx * (cw + 6)
                c.rect(x0, c.y - 50, cw, 50, fill=(1, 1, 1), stroke=(0.898, 0.878, 0.835))
                c.text(x0 + 8, c.y - 13, lbl, font="F3", size=6.8, color=(0.36, 0.38, 0.42))
                c.text(x0 + 8, c.y - 31, big, font="F2", size=14, color=(0.086, 0.094, 0.114))
                c.text(x0 + 8, c.y - 43, sub[:26], font="F1", size=7.2, color=(0.36, 0.38, 0.42))
            c.y -= 62

            for kpi in brief.get("scoKpis", []):
                c.ensure(18)
                vals = kpi.get("values") or []
                summary = f"{vals[0]['value']}" if len(vals) == 1 else f"{len(vals)} dimension slices"
                c.text(LEFT + 6, c.y, f"- {kpi['name']} [{kpi.get('cube','')}]", font="F3", size=8.5)
                c.text(LEFT + 340, c.y, summary, font="F2", size=8.5, color=(0.08, 0.42, 0.26))
                c.y -= 13
            c.y -= 6

        elif w == "actions":
            c.section_header("2. Before 9:00 AM Priority Actions & Active SCO Issues", "SC.Data.Issue")
            for act in brief.get("priorityActions", []):
                c.ensure(30)
                col = (0.784, 0.196, 0.098) if act["severity"] == "critical" else ((0.72, 0.42, 0.0) if act["severity"] == "warning" else (0.078, 0.424, 0.263))
                c.rect(LEFT, c.y - 10, 3, 10, fill=col)
                c.text(LEFT + 9, c.y - 7, f"[P{act['priority']} {act['category'].upper()}] {act['title'][:74]}", font="F2", size=9)
                c.text(LEFT + 9, c.y - 18, act["detail"][:92], font="F1", size=8, color=(0.36, 0.38, 0.42))
                c.y -= 26
            open_iss = brief.get("openIssues", [])
            if open_iss:
                c.ensure(22)
                c.text(LEFT + 4, c.y - 4, f"Open SCO Issues ({len(open_iss)}):", font="F2", size=8.5, color=(0.784, 0.196, 0.098))
                c.y -= 16
                for iss in open_iss[:5]:
                    c.ensure(16)
                    c.text(LEFT + 10, c.y, f"{iss['uid']} (SEV {iss['severity']}): {iss['description'][:72]}", font="F1", size=8)
                    c.y -= 13
            c.y -= 6

        elif w == "revenue":
            c.section_header("3. Total Revenue by Gift Basket ($)", "ShelfWatchRevenueCube")
            prods = brief.get("revenueByProduct", [])
            max_rev = max((p["revenue"] for p in prods), default=1.0)
            bar_x, bar_max_w = LEFT + 210, 230
            for p in prods:
                c.ensure(18)
                c.text(LEFT + 4, c.y - 8, f"{p['uid']} {p['name'][:28]}", font="F1", size=8.5)
                w_bar = max(4.0, bar_max_w * (p["revenue"] / max_rev))
                c.rect(bar_x, c.y - 10, w_bar, 9, fill=(0.14, 0.16, 0.20))
                c.text(bar_x + bar_max_w + 10, c.y - 8, f"${p['revenue']:,.2f} ({p['maxPackableBaskets']} packable)", font="F3", size=8)
                c.y -= 16
            c.y -= 8

        elif w == "suppliers":
            c.section_header("4. Supplier On-Time Delivery Scorecard (%)", "SupplyShipmentCube")
            sups = brief.get("supplierRankings", [])
            bar_x, bar_max_w = LEFT + 200, 175
            for s in sups:
                c.ensure(18)
                col = (0.784, 0.196, 0.098) if s["onTimeRate"] < 70 else ((0.85, 0.51, 0.0) if s["onTimeRate"] < 90 else (0.078, 0.424, 0.263))
                c.text(LEFT + 4, c.y - 8, f"{s['uid']} {s['name'][:25]}", font="F1", size=8.5)
                w_bar = max(4.0, bar_max_w * (s["onTimeRate"] / 100.0))
                c.rect(bar_x, c.y - 10, bar_max_w, 8, fill=(0.93, 0.92, 0.89))
                c.rect(bar_x, c.y - 10, w_bar, 8, fill=col)
                c.text(bar_x + bar_max_w + 10, c.y - 8, f"{s['onTimeRate']:.1f}% ({s['lateCount']} late, ${s['exposedOpenRevenue']:,.0f} PO)", font="F3", size=8)
                c.y -= 16
            c.y -= 8

        elif w == "humidity":
            c.section_header("5. Harrisburg Warehouse Humidity & Moisture Risk", "ShelfWatchHumidityCube")
            lat = hum.get("latest") or {}
            c.ensure(30)
            c.text(
                LEFT + 4,
                c.y - 6,
                f"Latest Telemetry: {lat.get('humidityPct', 0):.1f}% RH ({lat.get('riskLevel','NORMAL')}) | Temp {lat.get('temperatureC',0):.1f}C | Dew {lat.get('dewPointC',0):.1f}C | Source: {lat.get('source','')}",
                font="F2",
                size=8.5,
            )
            c.y -= 20
            for ep in hum.get("exposedParts", [])[:6]:
                c.ensure(14)
                c.text(LEFT + 8, c.y, f"{ep['productId']} {ep['name'][:26]} [{ep['sensitivity'].upper()}] - {int(ep['onHandQty']):,} on hand", font="F1", size=8)
                c.y -= 12
            c.y -= 8

        elif w == "fefo":
            c.section_header("6. Gift Basket BOM Bottlenecks & FEFO Picks", "ShelfWatchInventoryCube")
            for b in sorted(catalog.get("baskets", []), key=lambda x: x["maxPackableBaskets"]):
                c.ensure(15)
                bn = b.get("bottleneck") or {}
                c.text(
                    LEFT + 4,
                    c.y - 6,
                    f"{b['uid']} {b['name'][:30]}: {b['maxPackableBaskets']} packable (bottleneck {bn.get('itemId','')} = {int(bn.get('shippableQty',0))} qty)",
                    font="F1",
                    size=8.2,
                )
                c.y -= 13
            c.y -= 6

    pdf_bytes = c.finish_bytes()
    return base64.b64encode(pdf_bytes).decode("ascii")
}

}
