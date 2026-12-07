/// Idempotent Embedded Python CSV loader for CrunchCo and WeatherReading datasets into SC_Data.*
Class ShelfWatch.Loader Extends %RegisteredObject
{

ClassMethod LoadAll(pDataDir As %String = "/home/irisowner/shelfwatch/data/crunchco") As %String [ Language = python ]
{
    import csv, json, os, re, shutil, iris

    stage_dir = "/tmp/shelfwatch_stage"
    os.makedirs(stage_dir, exist_ok=True)

    # Exact CrunchCo CSV -> (SC_Data table, column mappings & transforms) in FK parent-first order
    specs = [
        ("locations.csv", "Location", {
            "ID": "uid", "Name": "name", "Type": "type", "Status": "status",
            "Street": "street", "City": "city", "State": "stateProvince",
            "Country": "country", "Zip": "postalCode", "Coordinates": "coordinates",
        }),
        ("carriers.csv", "Carrier", {
            "ID": "uid", "Name": "name", "Type": "type", "Status": "status",
        }),
        ("products.csv", "Product", {
            "ID": "uid", "Name": "name", "Type": "type", "Brand": "productBrand",
            "Category": "productCategory", "Family": "productFamily",
        }),
        ("suppliers.csv", "Supplier", {
            "ID": "uid", "Name": "name", "Type": "type", "Status": "status",
            "PrimaryLocation": "primaryLocationId",
        }),
        ("customers.csv", "Customer", {
            "ID": "uid", "Name": "name", "Type": "type", "Status": "status",
            "PrimaryLocation": "primaryLocationId",
        }),
        ("BOM.csv", "BOM", {
            "bomid": "uid", "ProductId": "productId", "ItemId": "itemId",
            "Parent Item Id": "parentItemId", "Quantity": "quantity",
            "Unit of Measure": "unitOfMeasure", "Is Alternate": "isAlternate",
            "SubstituteFor": "substituteFor",
        }),
        ("productInventory.csv", "ProductInventory", {
            "id": "uid", "LocationId": "siteLocationId", "ProductId": "productId",
            "Quantity": "quantity", "UoM": "quantityUom", "ExpirationDate": "expirationDate",
        }),
        ("inventoryThresholds.csv", "InventoryThreshold", {
            "id": "uid", "LocationId": "siteLocationId", "ProductId": "productId",
            "UpperThreshold": "quantityUpperThreshold", "LowerThreshold": "quantityLowerThreshold",
        }),
        ("demandPlan.csv", "DemandPlan", {
            "ID": "uid", "Product": "productId", "Location": "locationId",
            "StartDate": "startDate", "PeriodLength": "timeFrameDays",
            "Quantity": "quantity", "QuantityUOM": "quantityUom",
        }),
        ("purchaseOrders.csv", "PurchaseOrder", {
            "ID": "uid", "SupplierId": "supplierId", "Status": "orderStatus",
            "PlacedDate": "orderPlacedDate", "ShipTo": "shipToLocationId",
            "OrderValue": "orderValue", "ValueCurrency": "orderCurrency",
            "RequestShipDate": "requestedShipDate", "RequestedDeliveryDate": "requestedDeliveryDate",
        }),
        ("purchaseOrderLines.csv", "PurchaseOrderLine", {
            "ID": "uid", "OrderId": "purchaseOrderId", "lineNumber": "lineNumber",
            "ProductId": "productId", "Quantity": "quantity", "UoM": "unitOfMeasure",
            "Status": "status", "Value": "value", "Currency": "valueCurrency",
        }),
        ("supplyShipments.csv", "SupplyShipment", {
            "ID": "uid", "SupplierId": "supplierId", "Status": "status",
            "CarrierID": "carrierId", "OriginId": "originLocationId",
            "DestinationId": "destinationLocationId", "ShipDate": "actualShipDate",
            "ETA": "estimatedTimeOfArrival", "DeliveryDate": "actualTimeOfArrival",
            "RequestedDeliveryDate": "requestedTimeOfArrival",
            "CommittedDeliveryDate": "committedTimeOfArrival",
            "TransportMode": "transportMode", "LatestCoordinate": "latestCoordinate",
        }),
        ("supplyShipmentLines.csv", "SupplyShipmentLine", {
            "ID": "uid", "ShipmentId": "supplyShipmentId", "lineNumber": "lineNumber",
            "OrderLineId": "purchaseOrderLineId", "OrderId": "purchaseOrderId",
            "OrderLineNumber": "purchaseOrderLineNumber", "ProductId": "productId",
            "Quantity": "quantityShipped", "UoM": "unitOfMeasure",
        }),
        ("salesOrders.csv", "SalesOrder", {
            "ID": "uid", "CustomerId": "customerId", "Status": "orderStatus",
            "PlacedDate": "orderPlacedDate", "ShipTo": "shipToLocationId",
            "OrderValue": "orderValue", "ValueCurrency": "orderCurrency",
            "RequestShipDate": "requestedShipDate", "RequestedDeliveryDate": "requestedDeliveryDate",
            "CommittedShipDate": "committedShipDate", "CommittedDeliveryDate": "committedDeliveryDate",
        }),
        ("salesOrderLines.csv", "SalesOrderLine", {
            "ID": "uid", "OrderId": "salesOrderId", "lineNumber": "lineNumber",
            "ProductId": "productId", "Quantity": "quantity", "UoM": "unitOfMeasure",
            "Status": "status", "Value": "value", "Currency": "valueCurrency",
        }),
        ("salesShipments.csv", "SalesShipment", {
            "ID": "uid", "CustomerId": "customerId", "Status": "status",
            "CarrierID": "carrierId", "OriginId": "originLocationId",
            "DestinationId": "destinationLocationId", "ShipDate": "actualShipDate",
            "ETA": "estimatedTimeOfArrival", "DeliveryDate": "actualTimeOfArrival",
            "RequestedDeliveryDate": "requestedTimeOfArrival",
            "CommittedDeliveryDate": "committedTimeOfArrival",
            "TransportMode": "transportMode", "LatestCoordinate": "latestCoordinate",
        }),
        ("salesShipmentLines.csv", "SalesShipmentLine", {
            "ID": "uid", "ShipmentId": "salesShipmentId", "lineNumber": "lineNumber",
            "OrderLineId": "salesOrderLineId", "OrderId": "salesOrderId",
            "OrderLineNumber": "salesOrderLineNumber", "ProductId": "productId",
            "Quantity": "quantityShipped", "UoM": "unitOfMeasure",
        }),
    ]

    date_only_re = re.compile(r"^\d{4}-\d{2}-\d{2}$")

    def get_column_types(table_name):
        rs = iris.sql.exec(
            "SELECT COLUMN_NAME, DATA_TYPE FROM INFORMATION_SCHEMA.COLUMNS "
            "WHERE TABLE_SCHEMA='SC_Data' AND TABLE_NAME=?",
            table_name,
        )
        return {r[0]: r[1].lower() for r in rs}

    def get_existing_uids(table_name):
        rs = iris.sql.exec(f"SELECT uid FROM SC_Data.{table_name}")
        return {r[0] for r in rs if r[0] is not None}

    def norm_val(val, col_type):
        if val is None:
            return ""
        v = str(val).strip()
        if not v:
            return ""
        if col_type == "bit":
            low = v.lower()
            if low in ("yes", "true", "1", "y"):
                return "1"
            if low in ("no", "false", "0", "n"):
                return "0"
        if col_type == "timestamp" and date_only_re.match(v):
            return v + " 00:00:00"
        return v

    results = {}
    for filename, table_name, col_map in specs:
        csv_path = os.path.join(pDataDir, filename)
        if not os.path.isfile(csv_path):
            results[table_name] = {"status": "missing_file", "path": csv_path}
            continue

        col_types = get_column_types(table_name)
        existing_uids = get_existing_uids(table_name)

        target_cols = [c for c in col_map.values() if c in col_types]
        if table_name == "Location":
            for extra in ("latitude", "longitude"):
                if extra in col_types and extra not in target_cols:
                    target_cols.append(extra)
        elif table_name == "ProductInventory":
            for extra in ("lotNumber", "status", "inventoryType"):
                if extra in col_types and extra not in target_cols:
                    target_cols.append(extra)
        elif table_name in ("SupplyShipment", "SalesShipment"):
            if "deliveredDateTime" in col_types and "deliveredDateTime" not in target_cols:
                target_cols.append("deliveredDateTime")

        staged_rows = []
        with open(csv_path, "r", encoding="utf-8-sig", newline="") as f:
            reader = csv.DictReader(f)
            for row in reader:
                mapped = {}
                for src_col, dst_col in col_map.items():
                    if dst_col in col_types:
                        mapped[dst_col] = norm_val(row.get(src_col, ""), col_types[dst_col])
                uid = mapped.get("uid", "")
                if not uid or uid in existing_uids:
                    continue
                existing_uids.add(uid)

                if table_name == "Location":
                    coords = (row.get("Coordinates") or "").strip()
                    if "," in coords:
                        parts = [p.strip() for p in coords.split(",", 1)]
                        mapped["latitude"] = parts[0]
                        mapped["longitude"] = parts[1]
                    else:
                        mapped["latitude"] = ""
                        mapped["longitude"] = ""
                elif table_name == "ProductInventory":
                    mapped["lotNumber"] = "LOT-" + uid[:8].upper()
                    qty = float(mapped.get("quantity") or 0)
                    exp = (mapped.get("expirationDate") or "")[:10]
                    if qty <= 0:
                        mapped["status"] = "OutOfStock"
                    elif exp and exp < "2026-12-11":
                        mapped["status"] = "Expired"
                    else:
                        mapped["status"] = "Available"
                    mapped["inventoryType"] = "Warehouse"
                elif table_name in ("SupplyShipment", "SalesShipment"):
                    mapped["deliveredDateTime"] = mapped.get("actualTimeOfArrival", "")

                staged_rows.append([mapped.get(c, "") for c in target_cols])

        if staged_rows:
            staged_path = os.path.join(stage_dir, f"{table_name}.csv")
            with open(staged_path, "w", encoding="utf-8", newline="") as sf:
                w = csv.writer(sf)
                w.writerow(target_cols)
                w.writerows(staged_rows)
            cols_sql = ", ".join(target_cols)
            sql = (
                f"LOAD DATA FROM FILE '{staged_path}' "
                f"INTO SC_Data.{table_name} ({cols_sql}) "
                f"USING {{\"from\":{{\"file\":{{\"header\":true}}}}}}"
            )
            iris.sql.exec(sql)

        cnt = list(iris.sql.exec(f"SELECT COUNT(*) FROM SC_Data.{table_name}"))[0][0]
        results[table_name] = {"inserted": len(staged_rows), "total": int(cnt)}

    shutil.rmtree(stage_dir, ignore_errors=True)
    return json.dumps(results)
}

ClassMethod LoadWeatherCsv(pCsvPath As %String = "/home/irisowner/shelfwatch/data/weather_history.csv") As %String [ Language = python ]
{
    import csv, json, os, iris

    if not os.path.isfile(pCsvPath):
        return json.dumps({"status": "missing_file", "path": pCsvPath})

    stage_path = "/tmp/shelfwatch_weather_stage.csv"
    existing = {r[0] for r in iris.sql.exec("SELECT uid FROM SC_Data.WeatherReading") if r[0]}
    cols = ["uid", "locationId", "recordedAt", "temperatureC", "humidityPct", "dewPointC", "riskLevel", "source"]
    rows = []
    with open(pCsvPath, "r", encoding="utf-8-sig", newline="") as f:
        for row in csv.DictReader(f):
            uid = (row.get("uid") or "").strip()
            if not uid or uid in existing:
                continue
            existing.add(uid)
            rows.append([row.get(c, "") for c in cols])

    if rows:
        with open(stage_path, "w", encoding="utf-8", newline="") as sf:
            w = csv.writer(sf)
            w.writerow(cols)
            w.writerows(rows)
        cols_sql = ", ".join(cols)
        iris.sql.exec(
            f"LOAD DATA FROM FILE '{stage_path}' "
            f"INTO SC_Data.WeatherReading ({cols_sql}) "
            f"USING {{\"from\":{{\"file\":{{\"header\":true}}}}}}"
        )
        os.remove(stage_path)

    total = list(iris.sql.exec("SELECT COUNT(*) FROM SC_Data.WeatherReading"))[0][0]
    return json.dumps({"inserted": len(rows), "total": int(total)})
}

}
