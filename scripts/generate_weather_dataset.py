#!/usr/bin/env python3
"""Standalone generator for ShelfWatch custom WeatherReading dataset (data/weather_history.csv)."""

import argparse
import csv
import datetime
import math
import os


def generate_rows(scenario: str) -> list[dict]:
    start = datetime.datetime(2026, 12, 9, 12, 0, 0)
    rows = []
    for i in range(48):
        ts = start + datetime.timedelta(hours=i)
        t = i / 47.0
        if scenario == "storm":
            hum = round(50.0 + 30.0 * (t ** 1.4) + 1.2 * math.sin(i * 0.4), 1)
            temp = round(8.5 + 3.2 * t + 1.0 * math.sin(i * 0.3), 1)
        elif scenario == "cold-snap":
            hum = round(38.0 + 8.0 * t + 1.2 * math.sin(i * 0.4), 1)
            temp = round(-1.5 + 2.0 * math.sin((i - 4) * 2 * math.pi / 24.0), 1)
        else:  # baseline
            hum = round(44.0 + 18.0 * t + 1.5 * math.sin(i * 0.4), 1)
            temp = round(3.4 + 2.2 * math.sin((i - 4) * 2 * math.pi / 24.0) - 0.6 * t, 1)

        dew = round(temp - ((100.0 - hum) / 5.0), 1)
        risk = "WARNING" if hum >= 65.0 else ("WATCH" if hum >= 60.0 else "NORMAL")
        rows.append(
            {
                "uid": f"WR-LOC-WARE-001-{ts.strftime('%Y%m%d%H%M')}",
                "locationId": "LOC-WARE-001",
                "recordedAt": ts.strftime("%Y-%m-%d %H:%M:%S"),
                "temperatureC": temp,
                "humidityPct": hum,
                "dewPointC": dew,
                "riskLevel": risk,
                "source": "HistoricalSensor",
            }
        )
    return rows


def main():
    parser = argparse.ArgumentParser(description="Generate Harrisburg warehouse weather dataset")
    parser.add_argument(
        "--scenario",
        choices=["baseline", "storm", "cold-snap"],
        default="baseline",
        help="Weather trajectory leading into Dec 11, 2026",
    )
    parser.add_argument(
        "--out",
        default=os.path.join(os.path.dirname(__file__), "..", "data", "weather_history.csv"),
        help="Output CSV path",
    )
    parser.add_argument(
        "--check",
        action="store_true",
        help="Verify row generation without overwriting existing file",
    )
    args = parser.parse_args()

    rows = generate_rows(args.scenario)
    if args.check:
        print(f"CHECK OK: {len(rows)} rows generated for scenario={args.scenario} (first={rows[0]['humidityPct']}%, last={rows[-1]['humidityPct']}%)")
        return

    out_path = os.path.abspath(args.out)
    os.makedirs(os.path.dirname(out_path), exist_ok=True)
    with open(out_path, "w", newline="") as f:
        w = csv.DictWriter(
            f,
            fieldnames=[
                "uid", "locationId", "recordedAt", "temperatureC",
                "humidityPct", "dewPointC", "riskLevel", "source",
            ],
        )
        w.writeheader()
        w.writerows(rows)
    print(f"Wrote {len(rows)} rows to {out_path} (scenario={args.scenario})")


if __name__ == "__main__":
    main()
