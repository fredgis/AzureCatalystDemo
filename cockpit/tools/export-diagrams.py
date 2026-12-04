"""Exports the architecture diagrams of the cockpit to docs/media/architecture-<view>.svg.

The README and the docs show exactly what the cockpit draws. Each file is standalone: the icons it uses
are copied inside, nothing is fetched. Needs the cockpit running (node cockpit/server.js) and Python
Playwright, which drives the Microsoft Edge already installed on the PC.

    python cockpit/tools/export-diagrams.py [cockpit URL]
"""
import pathlib
import sys

from playwright.sync_api import sync_playwright

ROOT = pathlib.Path(__file__).resolve().parents[2]
OUT = ROOT / "docs" / "media"
URL = sys.argv[1] if len(sys.argv) > 1 else "http://localhost:8080/"

OUT.mkdir(parents=True, exist_ok=True)
with sync_playwright() as p:
    browser = p.chromium.launch(channel="msedge", headless=True)
    page = browser.new_page()
    page.goto(URL, wait_until="networkidle")
    page.wait_for_function("window.exportDiagrams && document.querySelector('#arch-figure svg use')")
    for name, svg in page.evaluate("window.exportDiagrams()").items():
        target = OUT / f"architecture-{name}.svg"
        target.write_text('<?xml version="1.0" encoding="UTF-8"?>\n' + svg + "\n", encoding="utf-8")
        print(f"written {target.relative_to(ROOT)} ({target.stat().st_size // 1024} KB)")
    browser.close()
