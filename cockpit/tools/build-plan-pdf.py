"""Builds the printable project plan (docs/report/migration-plan.pdf) from docs/report/migration-plan.md.

The Markdown file is the single source. This script renders it as an A4 document: a cover with the document
control block and the contents, then the eight sections with running headers and footers, tables, callouts and
the architecture and Gantt figures embedded as vectors. Microsoft Edge prints the page through Playwright.

    python cockpit/tools/build-plan-pdf.py
    python cockpit/tools/build-plan-pdf.py --check            (all checks, renders in memory, writes no PDF)
    python cockpit/tools/build-plan-pdf.py --preview <folder> (also writes one PNG per page, needs PyMuPDF)

Before it renders, the build lints the text (no em or en dashes, no banned buzzwords, no development
vocabulary) and checks the prerequisite register against the generated plan. After it renders, it checks the
page count, that nothing is wider than the text column, and it fills the page numbers of the contents.
"""
import argparse
import base64
import html
import json
import pathlib
import re
import sys

import markdown
from playwright.sync_api import sync_playwright

ROOT = pathlib.Path(__file__).resolve().parents[2]
MEDIA = ROOT / "docs" / "media"
SRC = ROOT / "docs" / "report" / "migration-plan.md"
OUT_PDF = ROOT / "docs" / "report" / "migration-plan.pdf"
PLAN_JSON = ROOT / "artifacts" / "03-prerequisite-plan.json"

PROJECT = "CONTOSO-AZMIG-2026"
PAGE_RANGE = (10, 12)
BANNED = ["seamless", "robust", "leverage", "delve", "showcase", "journey", "posture", "pivotal", "crucial", "landscape", "comprehensive", "empowering", "unlocking"]
DEV_WORDS = ["demo", "cockpit", "reference run", "sha256", "artifacts/", "rehearsal script", "free offer", "presenter", "the trap"]

STATUS = {"Open": "warn", "In Progress": "info", "N/A": "mute"}
GATE = {"G1": "gate", "G2": "gate", "G3": "gate", "None": "mute"}
VERDICT = {"Selected": "ok", "Ruled out": "err", "Held in reserve": "warn"}
ELIGIBLE = {"eligible": "ok", "eligible_with_remediation": "info", "unsupported": "err", "excluded_by_preference": "mute"}
CALLOUT = {"NOTE": ("note", "Note"), "IMPORTANT": ("important", "Important"), "WARNING": ("warning", "Warning")}
# Node labels of the shared architecture diagrams that name the delivery setup, restated for the customer plan.
SVG_RELABEL = {"Presenter PC": "Delivery workstation", "(the customer VPN)": "(private link)"}

# Column classes by first header cell, then the fixed column widths each class applies in the CSS.
TABLE_CLASS = {"SPN": "raci", "WBS": "wbs", "Time": "runbook", "ID/Requirement": "reg", "ID/Risk": "risk", "Field": "ctl", "Version": "rev", "Role": "sign"}


def esc(s):
    return html.escape(str(s), quote=True)


def plain(s):
    return html.unescape(re.sub(r"<[^>]+>", "", s)).strip()


def b64(path, mime):
    data = path.read_bytes()
    if mime == "image/svg+xml":
        svg = data.decode("utf-8")
        for old, new in SVG_RELABEL.items():
            svg = svg.replace(old, new)
        data = svg.encode("utf-8")
    return f"data:{mime};base64," + base64.b64encode(data).decode("ascii")


# ----------------------------------------------------------------------------------------------
# Markdown to HTML
# ----------------------------------------------------------------------------------------------
def md_html(text):
    return markdown.markdown(text, extensions=["tables", "fenced_code"])


def pill(text, tone):
    return f'<span class="pill p-{tone}">{esc(text)}</span>'


def table_html(match):
    t = match.group(0)
    heads = [plain(h) for h in re.findall(r"<th[^>]*>(.*?)</th>", t, re.S)]
    key = heads[0] if heads else ""
    if key == "ID" and "Requirement" in heads:
        key = "ID/Requirement"
    elif key == "ID" and "Risk" in heads:
        key = "ID/Risk"
    cls = TABLE_CLASS.get(key, "")
    if not cls:
        rows = [plain(c) for c in re.findall(r"<tr>\s*<td[^>]*>(.*?)</td>", t, re.S)]
        if rows and max(len(r) for r in rows) <= 18:
            cls = "idcol"

    def cell(m):
        attrs, inner = m.group(1), m.group(2)
        txt = plain(inner)
        if cls == "raci" and txt in ("R", "A", "C", "I"):
            return f'<td{attrs} class="rc rc-{txt}">{txt}</td>'
        if txt in STATUS and "Status" in heads:
            return f"<td{attrs}>{pill(txt, STATUS[txt])}</td>"
        if txt in GATE and "Gate" in heads:
            return f"<td{attrs}>{pill(txt, GATE[txt])}</td>"
        if txt in VERDICT and "Verdict" in heads:
            return f"<td{attrs}>{pill(txt, VERDICT[txt])}</td>"
        code = re.fullmatch(r"\s*<code>(.*?)</code>\s*", inner, re.S)
        if code and code.group(1) in ELIGIBLE and "Result" in heads:
            return f"<td{attrs}>{pill(code.group(1), ELIGIBLE[code.group(1)])}</td>"
        return f"<td{attrs}>{inner}</td>"

    t = re.sub(r"<td([^>]*)>(.*?)</td>", cell, t, flags=re.S)
    return t.replace("<table>", f'<table class="tbl {cls}">', 1)


def diff_html(match):
    lines = html.unescape(match.group(1)).rstrip("\n").split("\n")
    out = []
    for line in lines:
        kind = "add" if line.startswith("+") else "del" if line.startswith("-") else "ctx"
        out.append(f'<span class="d-{kind}">{esc(line) or "&nbsp;"}</span>')
    return f'<pre class="code diff"><code>{"".join(out)}</code></pre>'


def post_process(h):
    h = re.sub(r"<!--\s*pagebreak\s*-->\s*<h2>", '<h2 class="pb">', h)
    h = re.sub(r"<table>.*?</table>", table_html, h, flags=re.S)
    h = re.sub(r'<pre><code class="language-diff">(.*?)</code></pre>', diff_html, h, flags=re.S)

    def callout(m):
        kind, title = CALLOUT[m.group(1)]
        return f'<div class="callout c-{kind}"><div class="c-title">{title}</div><div class="c-body"><p>{m.group(2).strip()}</p></div></div>'

    h = re.sub(r"<blockquote>\s*<p>\[!(\w+)\]\s*(.*?)</p>\s*</blockquote>", callout, h, flags=re.S)

    def figure(m):
        alt, src = html.unescape(m.group(1)), m.group(2)
        path = (SRC.parent / src).resolve()
        mime = "image/svg+xml" if path.suffix == ".svg" else "image/png"
        return f'<figure class="fig"><img alt="{esc(alt)}" src="{b64(path, mime)}"><figcaption>{esc(alt)}</figcaption></figure>'

    h = re.sub(r'<p><img alt="([^"]*)" src="([^"]*)"\s*/?></p>', figure, h)
    return h


def split_source(text):
    m = re.match(r"# (.+?)\n+(.+?)\n+## Document control\n(.*?)(?=\n## )", text, re.S)
    if not m:
        sys.exit("migration-plan.md must start with the title, the subtitle and a Document control section")
    return m.group(1).strip(), m.group(2).strip(), m.group(3), text[m.end():]


# ----------------------------------------------------------------------------------------------
# Cover
# ----------------------------------------------------------------------------------------------
def cover(title, subtitle, control_md, toc):
    ctl = post_process(md_html(control_md))
    items = "".join(
        f'<li><span class="t-n">{esc(n)}</span><span class="t-t">{esc(t)}</span><span class="t-d"></span><span class="t-p">{pg}</span></li>'
        for n, t, pg in toc
    )
    return f"""
<section class="cover">
  <div class="cv-top"><span>Microsoft Solutions Partner</span><span class="cv-class">Customer Confidential</span></div>
  <div class="cv-desig">Data &amp; AI  \u00b7  Digital &amp; App Innovation</div>
  <div class="cv-block">
    <div class="cv-eyebrow">Project migration plan  \u00b7  {PROJECT}</div>
    <div class="cv-title">{esc(title)}</div>
    <p class="cv-sub">{esc(subtitle)}</p>
  </div>
  <div class="cv-ctl">{ctl}</div>
  <div class="cv-toc"><div class="cv-toc-h">Contents</div><ol>{items}</ol></div>
  <div class="cv-foot">Prepared for Contoso Ltd by the Microsoft Solutions Partner delivery team. This document is confidential and may not be shared outside Contoso Ltd and the Partner.</div>
</section>"""


CSS = r"""
@page {
  size: A4;
  margin: 20mm 15mm 17mm 15mm;
  @top-left { content: "CONTOSO-AZMIG-2026  \00B7  CONTOSO ORDERS MIGRATION PROJECT PLAN"; width: 62%; font: 600 6.8pt "Segoe UI", sans-serif; letter-spacing: .08em; color: #5a6672; vertical-align: bottom; padding-bottom: 2.6mm; border-bottom: .6pt solid #c8d0d8; }
  @top-right { content: "CUSTOMER CONFIDENTIAL  \00B7  VERSION 1.0"; width: 38%; font: 600 6.8pt "Segoe UI", sans-serif; letter-spacing: .08em; color: #5a6672; text-align: right; vertical-align: bottom; padding-bottom: 2.6mm; border-bottom: .6pt solid #c8d0d8; }
  @bottom-left { content: "Microsoft Solutions Partner  \00B7  Data & App Modernization Practice"; font: 7pt "Segoe UI", sans-serif; color: #66727e; vertical-align: top; padding-top: 4mm; }
  @bottom-right { content: "Page " counter(page) " of " counter(pages); font: 600 7pt "Segoe UI", sans-serif; color: #33404c; vertical-align: top; padding-top: 4mm; }
}
@page :first {
  margin: 0;
  @top-left { content: none; border: 0; } @top-right { content: none; border: 0; }
  @bottom-left { content: none; } @bottom-right { content: none; }
}
:root {
  --font: "Segoe UI Variable Text", "Segoe UI", system-ui, sans-serif;
  --display: "Segoe UI Variable Display", "Segoe UI", system-ui, sans-serif;
  --mono: "Cascadia Mono", Consolas, monospace;
  --ink: #1b2430; --ink2: #36424f; --ink3: #5a6672; --ink4: #7a8692;
  --line: #dde3e9; --line2: #c3ccd5; --bg2: #f6f8fb; --bg3: #edf1f5;
  --navy: #0c3a63; --blue: #0f548c; --blue2: #0f6cbd; --tint: #e9f1fa; --tint-line: #b5cfe8;
  --ok: #0e700e; --ok-tint: #e7f4e7; --ok-line: #9fd29f;
  --warn: #8a4b00; --warn-tint: #fff3cd; --warn-line: #efd488;
  --err: #a4262c; --err-tint: #fdeaec; --err-line: #eeacb2;
  --gate: #8a4a06; --gate-tint: #fdeedc; --gate-line: #f0c48f;
}
* { box-sizing: border-box; -webkit-print-color-adjust: exact; print-color-adjust: exact; }
html { font-size: 10pt; }
body { margin: 0; font: 8.4pt/1.44 var(--font); color: var(--ink2); background: #fff; }
h1, h2, h3, h4 { font-family: var(--display); color: var(--ink); margin: 0; font-weight: 600; break-after: avoid; }
p { margin: 0 0 2mm; }
ul { margin: 0 0 2.2mm; padding-left: 4.6mm; } li { margin-bottom: .6mm; }
code { font: 7.3pt/1.4 var(--mono); background: var(--bg3); padding: .12mm .9mm; border-radius: .7mm; color: #26323e; overflow-wrap: anywhere; }
strong { color: var(--ink); font-weight: 600; }
a { color: var(--blue2); text-decoration: none; }
a[href^="http"]::after { content: "  " attr(href); font: 6.2pt var(--mono); color: var(--ink4); overflow-wrap: anywhere; }

/* Cover */
.cover { position: relative; width: 210mm; height: 296.4mm; overflow: hidden; padding: 20mm 20mm 13mm 30mm; display: flex; flex-direction: column; background: #fff; }
.cover::before { content: ""; position: absolute; left: 0; top: 0; bottom: 0; width: 11mm; background: var(--navy); }
.cover::after { content: ""; position: absolute; left: 11mm; top: 0; bottom: 0; width: 1.6mm; background: var(--blue2); }
.cv-top { display: flex; justify-content: space-between; font: 700 8pt var(--font); letter-spacing: .15em; text-transform: uppercase; color: var(--navy); }
.cv-class { color: var(--gate); }
.cv-desig { font: 400 8.6pt var(--font); color: var(--ink3); margin-top: 1.2mm; }
.cv-block { margin-top: 26mm; padding-bottom: 7mm; border-bottom: .9pt solid var(--navy); }
.cv-eyebrow { font: 700 7.8pt var(--font); letter-spacing: .15em; text-transform: uppercase; color: var(--blue2); margin-bottom: 4mm; }
.cv-title { font: 700 27pt/1.12 var(--display); letter-spacing: -.015em; color: var(--navy); margin: 0 0 5mm; max-width: 150mm; }
.cv-sub { font: 400 11.5pt/1.45 var(--font); color: var(--ink2); margin: 0; max-width: 140mm; }
.cv-ctl { margin-top: 8mm; }
.cv-ctl .tbl { font-size: 8.4pt; }
.cv-ctl .tbl td { padding: 1.5mm 2.4mm; }
.cv-ctl .ctl td:first-child { width: 38mm; font-weight: 600; color: var(--navy); background: var(--bg2); }
.cv-ctl .tbl.ctl th { display: none; }
.cv-ctl .tbl.rev { font-size: 7.6pt; margin-top: 4mm; }
.cv-ctl .tbl.rev td:first-child { width: 14mm; }
.cv-toc { margin-top: 7mm; }
.cv-toc-h { font: 700 7.2pt var(--font); letter-spacing: .15em; text-transform: uppercase; color: var(--ink3); margin-bottom: 1.6mm; }
.cv-toc ol { list-style: none; margin: 0; padding: 0; }
.cv-toc li { display: flex; align-items: baseline; gap: 1.6mm; margin: 0; padding: .9mm 0; font-size: 8.6pt; }
.t-n { width: 5mm; font: 700 8.6pt var(--display); color: var(--blue2); }
.t-d { flex: 1; border-bottom: .6pt dotted var(--line2); transform: translateY(-1mm); }
.t-p { font: 600 8.6pt var(--display); color: var(--navy); }
.cv-foot { margin-top: auto; padding-top: 4mm; font-size: 7.2pt; line-height: 1.45; color: var(--ink3); border-top: .5pt solid var(--line2); }

/* Body */
.doc { width: 100%; }
h2 { font: 700 15.5pt/1.2 var(--display); letter-spacing: -.01em; color: var(--navy); padding-bottom: 1.8mm; border-bottom: 1.1pt solid var(--navy); margin: 4.6mm 0 2.6mm; }
h2.pb { break-before: page; margin-top: 0; }
.doc > h2:first-child { margin-top: 0; }
h3 { font: 700 10pt/1.25 var(--display); color: var(--blue); margin: 3.8mm 0 1.5mm; }
h4 { font: 700 7.4pt var(--font); letter-spacing: .1em; text-transform: uppercase; color: var(--ink3); margin: 3mm 0 1.4mm; }

/* Tables */
.tbl { width: 100%; border-collapse: collapse; margin: 0 0 2.6mm; font-size: 7.4pt; line-height: 1.33; }
.tbl th { text-align: left; font: 700 6.3pt var(--font); letter-spacing: .08em; text-transform: uppercase; color: #fff; background: var(--navy); padding: 1.5mm 2mm 1.4mm; vertical-align: bottom; }
.tbl td { padding: .78mm 1.7mm; border-bottom: .5pt solid var(--line); vertical-align: top; overflow-wrap: break-word; }
.tbl tbody tr:nth-child(even) td { background: #f7f9fc; }
.tbl tr { break-inside: avoid; }
.tbl thead { display: table-header-group; }
.tbl td:first-child { color: var(--ink); font-weight: 600; }
.tbl.idcol td:first-child, .tbl.reg td:first-child, .tbl.wbs td:first-child, .tbl.runbook td:first-child, .tbl.risk td:first-child { white-space: nowrap; }
.tbl.reg, .tbl.wbs, .tbl.runbook, .tbl.raci, .tbl.risk { table-layout: fixed; }
.tbl.risk { font-size: 7pt; line-height: 1.3; }
.tbl.risk th:nth-child(1) { width: 10mm; } .tbl.risk th:nth-child(2) { width: 47mm; } .tbl.risk th:nth-child(3) { width: 13mm; }
.tbl.risk th:nth-child(4) { width: 47mm; } .tbl.risk th:nth-child(5) { width: 40mm; } .tbl.risk th:nth-child(6) { width: 23mm; }
.tbl.risk td:nth-child(3) { white-space: nowrap; }
.tbl.sign { table-layout: fixed; }
.tbl.sign th:nth-child(1) { width: 44mm; } .tbl.sign th:nth-child(2) { width: 62mm; } .tbl.sign th:nth-child(3) { width: 28mm; } .tbl.sign th:nth-child(4) { width: 30mm; } .tbl.sign th:nth-child(5) { width: 16mm; }
.tbl.sign td { height: 8mm; vertical-align: middle; border-bottom: .6pt solid var(--line2); }
.tbl.reg { font-size: 6.9pt; line-height: 1.28; }
.tbl.reg td { padding: .65mm 1.5mm; } .tbl.reg code { font-size: 6.2pt; }
.tbl.reg th:nth-child(1) { width: 14mm; } .tbl.reg th:nth-child(2) { width: 58mm; } .tbl.reg th:nth-child(3) { width: 25mm; }
.tbl.reg th:nth-child(4) { width: 50mm; } .tbl.reg th:nth-child(5) { width: 12mm; } .tbl.reg th:nth-child(6) { width: 18mm; }
.tbl.wbs { font-size: 7pt; line-height: 1.3; }
.tbl.wbs td { padding: .65mm 1.5mm; }
.tbl.wbs th:nth-child(1) { width: 9mm; } .tbl.wbs th:nth-child(2) { width: 44mm; } .tbl.wbs th:nth-child(3) { width: 33mm; }
.tbl.wbs th:nth-child(4) { width: 29mm; } .tbl.wbs th:nth-child(5) { width: 65mm; }
.tbl.runbook { font-size: 7.2pt; }
.tbl.runbook th:nth-child(1) { width: 12mm; } .tbl.runbook th:nth-child(2) { width: 25mm; } .tbl.runbook th:nth-child(3) { width: 95mm; } .tbl.runbook th:nth-child(4) { width: 48mm; }
.tbl.raci { font-size: 7.1pt; }
.tbl.raci th:first-child { width: 60mm; }
.tbl.raci th, .tbl.raci td { padding-left: 1mm; padding-right: 1mm; }
.tbl.raci td:first-child { padding-left: 2mm; }
.tbl.raci th:not(:first-child), .tbl.raci td:not(:first-child) { text-align: center; width: 13.3mm; }
.rc { font-weight: 700; color: var(--ink4); }
.rc-A { background: var(--navy) !important; color: #fff; }
.rc-R { background: var(--tint) !important; color: var(--blue); }
.pill { display: inline-block; padding: .15mm 1.8mm .2mm; border-radius: 99mm; font: 600 6.6pt/1.35 var(--font); white-space: nowrap; border: .5pt solid transparent; }
.p-ok { background: var(--ok-tint); color: var(--ok); border-color: var(--ok-line); }
.p-warn { background: var(--warn-tint); color: var(--warn); border-color: var(--warn-line); }
.p-err { background: var(--err-tint); color: var(--err); border-color: var(--err-line); }
.p-info { background: var(--tint); color: var(--blue); border-color: var(--tint-line); }
.p-mute { background: var(--bg3); color: var(--ink3); border-color: var(--line); }
.p-gate { background: var(--gate-tint); color: var(--gate); border-color: var(--gate-line); }

/* Callouts */
.callout { break-inside: avoid; margin: 0 0 3.4mm; padding: 2.2mm 3.4mm 2.4mm 4mm; border: .6pt solid var(--cl); border-left: 1.4mm solid var(--cc); border-radius: 0 1.6mm 1.6mm 0; background: var(--ct); }
.c-title { font: 700 6.8pt var(--font); letter-spacing: .12em; text-transform: uppercase; color: var(--cc); margin-bottom: .8mm; }
.c-body { font-size: 8.3pt; line-height: 1.45; } .c-body p { margin: 0; }
.c-note { --cc: var(--blue2); --ct: var(--tint); --cl: var(--tint-line); }
.c-important { --cc: #5c2d91; --ct: #f4effa; --cl: #d9c9f0; }
.c-warning { --cc: #b4470a; --ct: #fff6ee; --cl: #fdcfb4; }

/* Code and figures */
.code { margin: 0 0 3mm; padding: 2mm 3mm; background: #f5f7fa; border: .6pt solid var(--line); border-radius: 1.6mm; font: 6.8pt/1.45 var(--mono); color: #24292f; white-space: pre-wrap; overflow-wrap: anywhere; break-inside: avoid; }
.code code { font: inherit; background: none; padding: 0; }
.diff .d-add, .diff .d-del, .diff .d-ctx { display: block; margin: 0 -3mm; padding: 0 3mm; }
.diff .d-add { background: #e3f4e3; color: #0b5d0b; } .diff .d-del { background: #fbe4e6; color: #8e0c18; }
.fig { margin: 0 0 2.4mm; padding: 1.6mm 2.2mm 1.2mm; border: .6pt solid var(--line); border-radius: 1.8mm; background: #fff; break-inside: avoid; }
.fig img { display: block; width: 100%; height: auto; }
.fig figcaption { margin-top: 1.2mm; font-size: 7.2pt; color: var(--ink3); text-align: center; }
"""


# ----------------------------------------------------------------------------------------------
# Build and checks
# ----------------------------------------------------------------------------------------------
def build_html(toc_pages=None):
    text = SRC.read_text(encoding="utf-8")
    title, subtitle, control_md, body_md = split_source(text)
    body = post_process(md_html(body_md))
    heads = [plain(h) for h in re.findall(r"<h2[^>]*>(.*?)</h2>", body, re.S)]
    toc = []
    for i, h in enumerate(heads):
        num, _, name = h.partition(". ")
        toc.append((num + ".", name, (toc_pages or {}).get(h, "00")))
    doc = f'<main class="doc">{body}</main>'
    page = f'<!DOCTYPE html><html lang="en"><head><meta charset="utf-8"><title>{esc(title)}</title><style>{CSS}</style></head><body>{cover(title, subtitle, control_md, toc)}{doc}</body></html>'
    return page, heads


def lint(page_html):
    text = re.sub(r"<style.*?</style>", " ", page_html, flags=re.S)
    text = re.sub(r"<img[^>]*>", " ", text)
    text = re.sub(r"<[^>]+>", " ", text)
    problems = []
    for src_name, src in (("page text", text), (SRC.name, SRC.read_text(encoding="utf-8")), ("migration-gantt.svg", (MEDIA / "migration-gantt.svg").read_text(encoding="utf-8"))):
        for ch, name in (("\u2014", "em dash"), ("\u2013", "en dash")):
            if ch in src:
                problems.append(f"{name} in {src_name}")
        for word in BANNED:
            if re.search(rf"\b{word}", src, re.I):
                problems.append(f"banned word '{word}' in {src_name}")
        for word in DEV_WORDS:
            if word in src.lower():
                problems.append(f"development vocabulary '{word}' in {src_name}")
    return problems


def check_register():
    md = SRC.read_text(encoding="utf-8")
    ids = re.findall(r"^\| ((?:COM|P23)-\d{3}) \|", md, re.M)
    problems = []
    if len(ids) != 21 or len(set(ids)) != 21:
        problems.append(f"the register lists {len(ids)} prerequisites, expected 21 distinct")
    if PLAN_JSON.exists():
        plan = json.loads(PLAN_JSON.read_text(encoding="utf-8-sig"))
        expected = {p["id"] for p in plan["prerequisites"]}
        if set(ids) != expected:
            problems.append(f"register IDs differ from the generated plan: {sorted(set(ids) ^ expected)}")
    return len(ids), problems


def overflow(browser, page_html):
    pg = browser.new_page(viewport={"width": 681, "height": 960})
    pg.emulate_media(media="print")
    pg.set_content(page_html, wait_until="load")
    found = pg.evaluate(
        """() => [...document.querySelectorAll('.doc *')]
            .filter((e) => e.getBoundingClientRect().right > 683 && !(e instanceof SVGElement))
            .map((e) => e.tagName.toLowerCase() + '.' + (e.className || '') + ' ' + (e.textContent || '').trim().slice(0, 40))
            .slice(0, 8)"""
    )
    pg.close()
    return found


def render(browser, page_html):
    pg = browser.new_page()
    pg.set_content(page_html, wait_until="load")
    pg.evaluate("document.fonts.ready")
    data = pg.pdf(prefer_css_page_size=True, print_background=True, tagged=True, outline=True)
    pg.close()
    return data


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--check", action="store_true", help="run every check and render in memory, write no PDF")
    ap.add_argument("--preview", help="folder for one PNG per page (needs PyMuPDF)")
    args = ap.parse_args()

    count, problems = check_register()
    print(f"register: {count} prerequisites, {len(problems)} differences")
    first, heads = build_html()
    problems += lint(first)
    for p in problems:
        print(f"  PROBLEM {p}")
    if problems:
        sys.exit("Fix the source before rendering.")
    print("lint: clean")

    import fitz  # PyMuPDF

    with sync_playwright() as p:
        browser = p.chromium.launch(channel="msedge", headless=True)
        wide = overflow(browser, first)
        if wide:
            browser.close()
            sys.exit("Content wider than the text column:\n  " + "\n  ".join(wide))
        doc = fitz.open(stream=render(browser, first), filetype="pdf")
        pages = {}
        for h in heads:
            snippet = re.sub(r"\s+", " ", h)[:34]
            for i, pg in enumerate(doc, start=1):
                if i > 1 and snippet in re.sub(r"\s+", " ", pg.get_text()):
                    pages[h] = i
                    break
        missing = [h for h in heads if h not in pages]
        if missing:
            browser.close()
            sys.exit(f"Sections not found in the render: {missing}")
        final_html, _ = build_html(pages)
        data = render(browser, final_html)
        browser.close()

    doc = fitz.open(stream=data, filetype="pdf")
    n = len(doc)
    print(f"render: {n} pages (limit {PAGE_RANGE[0]} to {PAGE_RANGE[1]})")
    rendered = "\n".join(pg.get_text() for pg in doc).lower()
    leaks = [w for w in DEV_WORDS + BANNED if w in rendered]
    if leaks or "\u2014" in rendered or "\u2013" in rendered:
        sys.exit(f"The rendered PDF text contains {leaks or 'a dash'}, including text inside the figures.")
    low = []
    for i, pg in enumerate(doc, start=1):
        if i == 1:
            continue
        bottoms = [b[3] for b in pg.get_text("blocks") if b[3] < pg.rect.height - 60]
        fill = (max(bottoms) - 62) / (pg.rect.height - 120) if bottoms else 0
        if fill < .5:
            low.append(f"page {i} {fill:.0%}")
    print("page fill below 50%: " + (", ".join(low) if low else "none"))
    print("sections: " + ", ".join(f"{h.split('.')[0]}@p{pages[h]}" for h in heads))
    if args.preview:
        out = pathlib.Path(args.preview)
        out.mkdir(parents=True, exist_ok=True)
        for i, pg in enumerate(doc, start=1):
            pg.get_pixmap(dpi=70).save(out / f"p{i:02d}.png")
        print(f"previews written to {out}")
    if not PAGE_RANGE[0] <= n <= PAGE_RANGE[1]:
        sys.exit("The page count is outside the target range. No PDF written.")
    if args.check:
        print("check only: no PDF written")
        return
    OUT_PDF.write_bytes(data)
    print(f"PDF written: {OUT_PDF} ({OUT_PDF.stat().st_size / 1024:.0f} KB, {n} pages)")


if __name__ == "__main__":
    main()
