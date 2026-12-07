#!/usr/bin/env python3
"""Headless Playwright browser verification and visual screenshot capture for ShelfWatch."""

import os
import sys
from playwright.sync_api import sync_playwright

URL = "http://localhost:52773/shelfwatch/"
SHOT_DIR = "/Users/a0000/projects/competition/shelfwatch-sco/docs/screenshots"
os.makedirs(SHOT_DIR, exist_ok=True)


def main():
    console_errors = []
    page_errors = []
    api_failures = []

    with sync_playwright() as p:
        browser = p.chromium.launch(headless=True)
        context = browser.new_context(viewport={"width": 1440, "height": 900}, device_scale_factor=2)
        page = context.new_page()

        page.on("console", lambda msg: console_errors.append(msg.text) if msg.type == "error" else None)
        page.on("pageerror", lambda err: page_errors.append(str(err)))
        page.on(
            "response",
            lambda res: api_failures.append(f"{res.status} {res.url}")
            if "/api/" in res.url and res.status >= 400
            else None,
        )

        # 1. Morning Brief
        page.goto(URL, wait_until="networkidle")
        page.wait_for_selector("text=Good morning, Sam.", timeout=15000)
        page.wait_for_timeout(600)
        page.screenshot(path=f"{SHOT_DIR}/01-morning-brief.png", full_page=True)

        # 1b. PDF Report Builder (Idea DPI-I-282)
        page.get_by_role("button", name="PDF Report", exact=True).click()
        page.wait_for_selector("text=IRIS BI PDF Report Builder", timeout=10000)
        page.get_by_role("button", name="Move revenue up").click()
        page.wait_for_timeout(300)
        page.screenshot(path=f"{SHOT_DIR}/06-pdf-report-builder.png", full_page=True)
        with page.expect_download() as dl_info:
            page.get_by_role("button", name="Export PDF Report").click()
        dl = dl_info.value
        dl_path = dl.path()
        with open(dl_path, "rb") as f:
            hdr = f.read(8)
        assert hdr.startswith(b"%PDF-1.4"), f"Unexpected PDF header: {hdr!r}"
        page.wait_for_selector("text=Downloaded shelfwatch-iris-bi-report.pdf", timeout=10000)
        page.get_by_role("button", name="Close PDF report builder").click()
        page.wait_for_timeout(200)

        # 2. Pick Desk — Component FEFO (PART004)
        nav = page.get_by_label("Primary navigation")
        nav.get_by_role("button", name="Pick Desk", exact=True).click()
        page.wait_for_selector("text=FEFO Pick Desk", timeout=10000)
        page.wait_for_selector("text=LOT-", timeout=10000)
        page.wait_for_timeout(400)
        page.screenshot(path=f"{SHOT_DIR}/02-pick-desk-fefo.png", full_page=True)

        # 3. Pick Desk — Gift Basket BOM (PROD004)
        page.get_by_role("button", name="Gift Basket BOM", exact=True).click()
        page.wait_for_selector("text=Limiting Component:", timeout=10000)
        page.wait_for_timeout(400)
        page.screenshot(path=f"{SHOT_DIR}/03-pick-desk-bom.png", full_page=True)

        # 4. Suppliers Scorecard
        nav.get_by_role("button", name="Suppliers", exact=True).click()
        page.wait_for_selector("text=Supplier Scorecard", timeout=10000)
        page.wait_for_selector("text=Prairie Crunch Snacks", timeout=10000)
        page.wait_for_timeout(400)
        page.screenshot(path=f"{SHOT_DIR}/04-suppliers.png", full_page=True)

        # 5. Humidity & Alerts -> Simulate Winter Storm (78% RH) -> Screenshot -> Reset
        nav.get_by_role("button", name="Humidity & Alerts", exact=True).click()
        page.wait_for_selector("text=CrunchCo Distribution Center", timeout=10000)
        page.get_by_role("button", name="Simulate Winter Storm (78% RH)").click()
        page.wait_for_selector("text=WARNING", timeout=15000)
        page.wait_for_selector("text=ISS-HUM-", timeout=15000)
        page.wait_for_timeout(700)
        page.screenshot(path=f"{SHOT_DIR}/05-humidity-storm.png", full_page=True)

        # Reset baseline so container stays clean
        page.get_by_role("button", name="Reset Baseline").click()
        page.wait_for_selector("text=61.9%", timeout=15000)
        page.wait_for_timeout(400)

        browser.close()

    print(f"console_errors={len(console_errors)} page_errors={len(page_errors)} api_failures={len(api_failures)}")
    for e in console_errors:
        print("CONSOLE ERROR:", e)
    for e in page_errors:
        print("PAGE ERROR:", e)
    for e in api_failures:
        print("API FAILURE:", e)

    if console_errors or page_errors or api_failures:
        sys.exit(1)
    print("PLAYWRIGHT UI VERIFICATION PASSED!")


if __name__ == "__main__":
    main()
