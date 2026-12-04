"""Checks the cockpit as a browser draws it, with the cockpit running (node cockpit/server.js).

    python cockpit/tools/check-cockpit.py [cockpit URL]

1. Icons: every icon of the three architecture diagrams is really painted (coloured pixels in its
   box). Geometry alone is not enough: a symbol kept in a display:none subtree has the right size
   and paints nothing, which is how blank icons once reached a presenter.
2. Diagrams: no text overlaps another text or an icon, and no arrow crosses a node label.
3. Page: no horizontal scroll at 1366 and 1600 pixels.

Exit code 1 when a check fails. Needs Python Playwright (Microsoft Edge) and Pillow.
"""
import io
import sys

from PIL import Image
from playwright.sync_api import sync_playwright

URL = sys.argv[1] if len(sys.argv) > 1 else "http://localhost:8080/"
VIEWS = ("before", "during", "after")
MIN_PAINT = 0.15

GEOMETRY = r"""
() => {
  const svg = document.querySelector('#arch-figure svg');
  const box = (e) => { const b = e.getBBox(); return { x: b.x, y: b.y, w: b.width, h: b.height }; };
  const items = [];
  svg.querySelectorAll('text').forEach((t) => { if (t.textContent.trim() && !t.closest('.badge')) items.push({ kind: t.getAttribute('class') || 'text', name: t.textContent, ...box(t) }); });
  svg.querySelectorAll('g.node > use').forEach((u) => items.push({ kind: 'icon', name: u.closest('g.node').dataset.node, ...box(u) }));
  const segments = [];
  svg.querySelectorAll('g.edge path').forEach((p) => {
    const pts = p.getAttribute('d').replace('M', '').split(' L').map((s) => s.split(',').map(Number));
    for (let i = 0; i < pts.length - 1; i++) {
      const [x1, y1] = pts[i]; const [x2, y2] = pts[i + 1];
      segments.push({ name: p.parentNode.dataset.edge || 'edge', x: Math.min(x1, x2) - 1, y: Math.min(y1, y2) - 1, w: Math.abs(x2 - x1) + 2, h: Math.abs(y2 - y1) + 2 });
    }
  });
  return { items, segments };
}
"""
ICONS = r"""
() => [...document.querySelectorAll('#arch-figure g.node > use')].map((u) => {
  const r = u.getBoundingClientRect();
  return { name: `${u.closest('g.node').dataset.node} (${u.getAttribute('href').slice(1)})`, x: r.x + scrollX, y: r.y + scrollY, w: r.width, h: r.height };
})
"""


def overlap(a, b, pad=1):
    return not (a["x"] + a["w"] <= b["x"] + pad or b["x"] + b["w"] <= a["x"] + pad or a["y"] + a["h"] <= b["y"] + pad or b["y"] + b["h"] <= a["y"] + pad)


def painted(image):
    rgb = image.convert("RGB")
    width, height = rgb.size
    hits = 0
    for y in range(height):
        for x in range(width):
            r, g, b = rgb.getpixel((x, y))
            top = max(r, g, b)
            if (top and (top - min(r, g, b)) / top > 0.25) or (0.2126 * r + 0.7152 * g + 0.0722 * b) / 255 < 0.55:
                hits += 1
    return hits / max(1, width * height)


failures = []
with sync_playwright() as p:
    browser = p.chromium.launch(channel="msedge", headless=True)
    page = browser.new_page(viewport={"width": 1600, "height": 1000})
    page.goto(URL, wait_until="networkidle")
    page.wait_for_function("document.querySelector('#arch-figure svg use')")
    for view in VIEWS:
        page.click(f"#tab-{view}")
        page.wait_for_timeout(300)
        shot = Image.open(io.BytesIO(page.screenshot(full_page=True)))
        for icon in page.evaluate(ICONS):
            ratio = painted(shot.crop((int(icon["x"]), int(icon["y"]), int(icon["x"] + icon["w"]), int(icon["y"] + icon["h"]))))
            if ratio < MIN_PAINT:
                failures.append(f"{view}: icon {icon['name']} not painted ({ratio:.0%} coloured)")
        geo = page.evaluate(GEOMETRY)
        items = geo["items"]
        for i, a in enumerate(items):
            for b in items[i + 1:]:
                if overlap(a, b):
                    failures.append(f"{view}: {a['kind']} '{a['name']}' overlaps {b['kind']} '{b['name']}'")
            if a["kind"] in ("label", "sub", "state"):
                for s in geo["segments"]:
                    if overlap(a, s, 0):
                        failures.append(f"{view}: arrow {s['name']} crosses '{a['name']}'")
    for width in (1366, 1600):
        page.set_viewport_size({"width": width, "height": 900})
        page.wait_for_timeout(300)
        extra = page.evaluate("document.documentElement.scrollWidth - innerWidth")
        if extra > 0:
            failures.append(f"page: horizontal scroll of {extra} px at {width} px")
    browser.close()

for f in failures:
    print("FAIL", f)
print(f"{len(failures)} problem(s)" if failures else "Cockpit OK: icons painted, no overlap, no horizontal scroll")
sys.exit(1 if failures else 0)
