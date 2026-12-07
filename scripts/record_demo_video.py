#!/usr/bin/env python3
"""Record a narrated ~2.5-minute ShelfWatch demo video (H.264 + AAC MP4) for Contest #50."""

import os
import shutil
import subprocess
import tempfile
import time
from playwright.sync_api import sync_playwright

URL = "http://localhost:52773/shelfwatch/"
OUT_MP4 = "/Users/a0000/projects/competition/shelfwatch-sco/docs/shelfwatch-demo.mp4"


def run(cmd: list[str]) -> str:
    res = subprocess.run(cmd, check=True, capture_output=True, text=True)
    return res.stdout.strip()


def probe_duration(path: str) -> float:
    out = run([
        "ffprobe", "-v", "error", "-show_entries", "format=duration",
        "-of", "default=noprint_wrappers=1:nokey=1", path,
    ])
    return float(out)


def pick_voice() -> str:
    voices = run(["say", "-v", "?"])
    for candidate in ("Samantha", "Daniel", "Alex"):
        for line in voices.splitlines():
            if line.startswith(candidate + " "):
                return candidate
    return ""


def make_audio(tmp: str, idx: int, text: str, voice: str) -> tuple[str, float]:
    aiff = os.path.join(tmp, f"seg_{idx}.aiff")
    wav = os.path.join(tmp, f"seg_{idx}.wav")
    cmd = ["say", "-r", "178", "-o", aiff]
    if voice:
        cmd.extend(["-v", voice])
    cmd.append(text)
    subprocess.run(cmd, check=True)
    subprocess.run(["ffmpeg", "-y", "-i", aiff, "-ar", "44100", "-ac", "1", wav], check=True, capture_output=True)
    return wav, probe_duration(wav)


def main():
    tmp = tempfile.mkdtemp(prefix="shelfwatch_vid_")
    video_dir = os.path.join(tmp, "raw_video")
    os.makedirs(video_dir, exist_ok=True)
    voice = pick_voice()
    print(f"Using macOS TTS voice: {voice or 'default'}")

    scenes = [
        (
            "brief",
            "It is Monday morning, December eleventh, at CrunchCo Distribution in Harrisburg. "
            "Instead of digging through seventeen spreadsheets, warehouse manager Sam opens ShelfWatch, "
            "built natively on InterSystems Supply Chain Orchestrator 2026 point 1. "
            "Right on the Morning Brief: 56 point 7 percent of inventory is at risk, 343 open orders need triage, "
            "and we can inspect all five live SCO Business KPIs backed by DeepSee cubes.",
        ),
        (
            "pdf",
            "ShelfWatch also implements InterSystems Community Idea DPI I 282: PDF reports for IRIS BI. "
            "Sam can reorder any dashboard widgets, customize the title, and export a printable PDF briefing directly from IRIS.",
        ),
        (
            "fefo",
            "On the Pick Desk, Sam checks Gingerbread Cookies, PART004. "
            "Our Embedded Python FEFO API skips 320 expired units and 160 units expiring within 21 days, "
            "and prints the exact next valid pick ticket: LOT 7C6C1FEC, along with the full audit trail and live REST endpoint.",
        ),
        (
            "bom",
            "Switching to Gift Basket BOM view for PROD004 reveals why assembly is capped: "
            "Candy Canes, PART001, have only 70 shippable units left, limiting today's output to 70 baskets against 128 in open demand.",
        ),
        (
            "suppliers",
            "Why are components tight? The Supplier Scorecard, powered by SCO's SupplyShipmentCube across 1,667 deliveries, "
            "flags Prairie Crunch Snacks at 59 point 6 percent on time and Golden Oven Bakery at 63 point 7 percent, "
            "with delayed in-transit shipments, GPS coordinates, and open PO exposure.",
        ),
        (
            "humidity",
            "Finally, winter humidity in Harrisburg sits at 61 point 9 percent. "
            "Triggering a simulated 78 percent winter storm sends telemetry through IRIS Interoperability's WeatherPollService and HumidityAlertProcess, "
            "spiking the WarehouseHumidityAlert KPI and raising a native SCO issue, which Sam mitigates and closes right from the console.",
        ),
        (
            "outro",
            "One docker compose command, eleven DeepSee cubes, five native SCO Business KPIs, and a Monday morning workflow ready for the warehouse floor. "
            "Thanks for watching ShelfWatch.",
        ),
    ]

    audio_segs = []
    for i, (key, narration) in enumerate(scenes):
        wav, dur = make_audio(tmp, i, narration, voice)
        audio_segs.append((key, wav, dur))
        print(f"  Audio [{key}]: {dur:.2f}s")

    # Build a single aligned narration track with padded silence between scenes
    events = []  # (start_sec, wav_path)

    with sync_playwright() as p:
        browser = p.chromium.launch(headless=True)
        context = browser.new_context(
            viewport={"width": 1440, "height": 900},
            record_video_dir=video_dir,
            record_video_size={"width": 1440, "height": 900},
        )
        page = context.new_page()
        t0 = time.monotonic()

        def pace_scene(scene_idx: int, action_fn):
            _, wav, aud_dur = audio_segs[scene_idx]
            start_s = time.monotonic() - t0
            events.append((start_s, wav))
            action_fn()
            elapsed = (time.monotonic() - t0) - start_s
            remaining = (aud_dur + 0.8) - elapsed
            if remaining > 0:
                page.wait_for_timeout(int(remaining * 1000))

        # Scene 0: Morning Brief + 5 Live SCO KPIs Drawer
        def s_brief():
            page.goto(URL, wait_until="networkidle")
            page.wait_for_selector("text=Good morning, Sam.", timeout=15000)
            page.wait_for_timeout(2000)
            page.get_by_role("button", name="Inspect 5 Live SCO KPIs").click()
            page.wait_for_selector("text=Live SCO Business KPIs", timeout=10000)
            page.wait_for_timeout(3500)
            page.get_by_role("button", name="Close SCO KPI drawer").click()
            page.wait_for_timeout(600)

        # Scene 1: Idea DPI-I-282 PDF Report Builder
        def s_pdf():
            page.get_by_role("button", name="PDF Report", exact=True).click()
            page.wait_for_selector("text=IRIS BI PDF Report Builder", timeout=10000)
            page.wait_for_timeout(1200)
            page.get_by_role("button", name="Move revenue up").click()
            page.wait_for_timeout(800)
            with page.expect_download():
                page.get_by_role("button", name="Export PDF Report").click()
            page.wait_for_selector("text=Downloaded shelfwatch-iris-bi-report.pdf", timeout=10000)
            page.wait_for_timeout(1500)
            page.get_by_role("button", name="Close PDF report builder").click()

        nav = page.get_by_label("Primary navigation")

        # Scene 2: Pick Desk FEFO
        def s_fefo():
            nav.get_by_role("button", name="Pick Desk", exact=True).click()
            page.wait_for_selector("text=LOT-7C6C1FEC", timeout=10000)
            page.wait_for_timeout(2500)
            page.get_by_role("button", name="IRIS REST API Inspector").click()
            page.wait_for_timeout(2200)
            page.get_by_role("button", name="IRIS REST API Inspector").click()

        # Scene 3: Pick Desk Gift Basket BOM
        def s_bom():
            page.get_by_role("button", name="Gift Basket BOM", exact=True).click()
            page.wait_for_selector("text=Limiting Component:", timeout=10000)
            page.wait_for_timeout(2500)

        # Scene 4: Suppliers Scorecard
        def s_suppliers():
            nav.get_by_role("button", name="Suppliers", exact=True).click()
            page.wait_for_selector("text=Supplier Scorecard", timeout=10000)
            page.wait_for_timeout(2500)
            page.get_by_text("Golden Oven Bakery").first.click()
            page.wait_for_timeout(2200)

        # Scene 5: Humidity & Alerts Storm -> Resolve -> Reset
        def s_humidity():
            nav.get_by_role("button", name="Humidity & Alerts", exact=True).click()
            page.wait_for_selector("text=CrunchCo Distribution Center", timeout=10000)
            page.wait_for_timeout(1500)
            page.get_by_role("button", name="Simulate Winter Storm (78% RH)").click()
            page.wait_for_selector("text=WARNING", timeout=15000)
            page.wait_for_selector("text=ISS-HUM-", timeout=15000)
            page.wait_for_timeout(2800)
            page.get_by_role("button", name="Resolve & Close in SCO").click()
            page.wait_for_selector("text=CLOSED", timeout=10000)
            page.wait_for_timeout(1800)

        # Scene 6: Reset baseline & Outro
        def s_outro():
            page.get_by_role("button", name="Reset Baseline").click()
            page.wait_for_selector("text=61.9%", timeout=15000)
            nav.get_by_role("button", name="Morning Brief", exact=True).click()
            page.wait_for_selector("text=Good morning, Sam.", timeout=10000)
            page.wait_for_timeout(2000)

        for idx, fn in enumerate([s_brief, s_pdf, s_fefo, s_bom, s_suppliers, s_humidity, s_outro]):
            pace_scene(idx, fn)

        video_path = page.video.path()
        context.close()
        browser.close()

    # Build delayed audio mix matching exact scene timestamps
    inputs = ["-i", video_path]
    filter_parts = []
    mix_labels = []
    for i, (start_s, wav) in enumerate(events):
        inputs.extend(["-i", wav])
        delay_ms = max(0, int(start_s * 1000))
        lbl = f"a{i}"
        filter_parts.append(f"[{i+1}:a]adelay={delay_ms}|{delay_ms}[{lbl}]")
        mix_labels.append(f"[{lbl}]")

    filter_complex = ";".join(filter_parts) + f";{''.join(mix_labels)}amix=inputs={len(events)}:normalize=0[aout]"
    os.makedirs(os.path.dirname(OUT_MP4), exist_ok=True)
    cmd = [
        "ffmpeg", "-y", *inputs,
        "-filter_complex", filter_complex,
        "-map", "0:v", "-map", "[aout]",
        "-c:v", "libx264", "-preset", "medium", "-crf", "23", "-pix_fmt", "yuv420p",
        "-c:a", "aac", "-b:a", "128k",
        "-movflags", "+faststart",
        OUT_MP4,
    ]
    subprocess.run(cmd, check=True, capture_output=True)
    shutil.rmtree(tmp, ignore_errors=True)
    dur = probe_duration(OUT_MP4)
    size_mb = os.path.getsize(OUT_MP4) / (1024 * 1024)
    print(f"WROTE {OUT_MP4}: duration={dur:.1f}s size={size_mb:.2f}MB")


if __name__ == "__main__":
    main()
