"""Builds the printable partner migration plan (docs/report/migration-plan.pdf).

A4, 14 pages: editorial cover, executive mandate, workload baseline and architecture, the target and
method decision, the master schedule with its Gantt chart, the 21-item prerequisite register with the
Go/No-Go gate, three workstream playbooks, and the decisions, risks, rollback and sign-off. The page is
plain HTML and CSS rendered by Microsoft Edge through Playwright, with the vector diagrams of docs/media
embedded at their native aspect ratio. Same Fluent 2 editorial system as build-report-pdf.py.

    python cockpit/tools/build-plan-pdf.py
    python cockpit/tools/build-plan-pdf.py --check            (full layout check, writes no PDF)
    python cockpit/tools/build-plan-pdf.py --preview <folder> (also writes one PNG per page, needs PyMuPDF)

Before it renders, the build compares the embedded facts with artifacts/ (recommendation, prerequisite
plans, evidence register), lints the text (no em or en dashes, no banned buzzwords), and after it renders
it checks that no section spilled onto an extra page and that nothing is wider than the text column.
"""
import argparse
import base64
import html
import json
import pathlib
import random
import re
import sys

from playwright.sync_api import sync_playwright

ROOT = pathlib.Path(__file__).resolve().parents[2]
MEDIA = ROOT / "docs" / "media"
ARTIFACTS = ROOT / "artifacts"
OUT_PDF = ROOT / "docs" / "report" / "migration-plan.pdf"
OUT_MD = ROOT / "docs" / "report" / "migration-plan.md"

TITLE = "Contoso Orders: partner migration plan"
TOOL = {"catalyst": "#0f6cbd", "modernize": "#24292f", "skills": "#037579", "partner": "#107c10"}
TOOL_NAMES = {"catalyst": "Azure Catalyst", "modernize": "Modernize CLI", "skills": "SQL migration skills", "partner": "Partner and ops"}

URL_CATALYST = "https://learn.microsoft.com/en-us/azure/migrate/migrate-services-overview?view=migrate"
URL_MODERNIZE = "https://learn.microsoft.com/en-us/azure/developer/github-copilot-app-modernization/overview"
URL_SKILLS = "https://github.com/microsoft/microsoft-sql/tree/main/plugins/microsoft-sql-migration"

BANNED = ["seamless", "robust", "leverage", "delve", "showcase", "journey", "posture", "pivotal", "crucial", "landscape", "comprehensive", "empowering", "unlocking"]


# ----------------------------------------------------------------------------------------------
# Source check: the embedded facts against artifacts/
# ----------------------------------------------------------------------------------------------
def _json(rel):
    p = ARTIFACTS / rel
    return json.loads(p.read_text(encoding="utf-8-sig")) if p.exists() else None


def statuses(name):
    plan = _json(name)
    if not plan:
        sys.exit(f"artifacts/{name} is missing: the register is drawn from it")
    return {p["id"]: p for p in plan["prerequisites"]}


def check_sources():
    problems, checked = [], 0

    def eq(label, got, want):
        nonlocal checked
        checked += 1
        if got != want:
            problems.append(f"{label}: artifact has {got!r}, plan says {want!r}")

    rec = _json("03-recommendation.json")
    if rec:
        eq("target", rec["recommendation"]["target"], "Azure SQL Managed Instance")
        eq("method", rec["recommendation"]["method"], "Azure DMS (offline)")
        eq("control plane", rec["recommendation"]["controlPlane"], "azure-migrate")
        eq("status", rec["metadata"]["recommendationStatus"], "provisional")
        eq("confidence", rec["metadata"]["confidence"], "low")
        eq("alternative", rec["alternative"]["target"], "SQL Server on Azure VM")
        trace = {t["target"]: (t["status"], t["ruleId"]) for t in rec["eligibilityTrace"]}
        for key, want in ELIGIBILITY_CHECK.items():
            eq(f"eligibility {key}", trace.get(key), want)
        methods = {m["method"]: m["status"] for m in rec["methodCandidates"]}
        eq("DMS online", methods["Azure DMS (online)"], "unavailable")
        eq("MI Link", methods["MI Link"], "unavailable")
        eq("unknown count", len(rec["unknowns"]), 11)
        eq("assumption count", len(rec["assumptions"]), 8)
    base, ev = statuses("03-prerequisite-plan.json"), statuses("03-prerequisite-plan-with-evidence.json")
    eq("register size", len(base), 21)
    for pid, *_ in COMMON + PATH:
        eq(f"{pid} in plan", pid in base and pid in ev, True)
    evidence = _json("03-evidence/evidence.json") or []
    eq("evidence records", len(evidence), 20)
    eq("evidence verified", sum(1 for e in evidence if e["status"] == "verified"), 18)
    return checked, problems


ELIGIBILITY_CHECK = {
    "sql_mi": ("eligible_with_remediation", "DEPENDENCY-INVENTORY"),
    "sql_vm": ("eligible", "MANAGEMENT-MODEL"),
    "sql_db": ("unsupported", "DEPENDENCY-INVENTORY"),
    "fabric_sql_db": ("unsupported", "FABRIC-TARGET"),
    "avs": ("excluded_by_preference", "MANAGEMENT-MODEL"),
    "arc_sql_mi": ("excluded_by_preference", "MANAGEMENT-MODEL"),
    "container": ("excluded_by_preference", "MANAGEMENT-MODEL"),
    "arc_in_place": ("excluded_by_preference", "ARC-IN-PLACE"),
}


# ----------------------------------------------------------------------------------------------
# Small HTML helpers (same conventions as build-report-pdf.py)
# ----------------------------------------------------------------------------------------------
def esc(s):
    return html.escape(str(s), quote=True)


_RAW_SPAN = re.compile(r'(<span class="(?:pill|small)[^"]*">.*?</span>)')
_TAG = re.compile(r"(<[^>]+>)")


def _inline(s):
    s = re.sub(r"`([^`]+)`", r"<code>\1</code>", s)
    return re.sub(r"\*\*([^*]+)\*\*", r"<strong>\1</strong>", s)


def m(s):
    out = []
    for part in _RAW_SPAN.split(str(s)):
        out.append(part if part.startswith('<span class="') else _inline(esc(part)))
    return "".join(out)


def markup(page_html):
    out, in_pre = [], False
    for part in _TAG.split(page_html):
        if part.startswith("<"):
            if part.startswith("<pre"):
                in_pre = True
            elif part.startswith("</pre"):
                in_pre = False
            out.append(part)
        else:
            out.append(part if in_pre else _inline(part))
    return "".join(out)


def b64(path, mime):
    return f"data:{mime};base64," + base64.b64encode(path.read_bytes()).decode("ascii")


def diagram(name, alt):
    return f'<img class="diagram" alt="{esc(alt)}" src="{b64(MEDIA / name, "image/svg+xml")}">'


def pill(text, tone="mute"):
    return f'<span class="pill p-{tone}">{esc(text)}</span>'


STATUS_PILL = {"confirmed": ("confirmed", "ok"), "unknown": ("unknown", "warn"), "not_applicable": ("n/a", "mute"), "missing": ("missing", "err")}


def spill(status):
    label, tone = STATUS_PILL[status]
    return pill(label, tone)


def table(headers, rows, cls="", widths=None):
    head = "".join(f"<th>{m(h)}</th>" for h in headers)
    body = "".join("<tr>" + "".join(f"<td>{m(c)}</td>" for c in row) + "</tr>" for row in rows)
    cols = f'<colgroup>{"".join(f"<col style=width:{w}>" for w in widths)}</colgroup>' if widths else ""
    return f'<table class="tbl {cls}">{cols}<thead><tr>{head}</tr></thead><tbody>{body}</tbody></table>'


def callout(kind, title, body_html):
    return f'<div class="callout c-{kind}"><div class="c-title">{esc(title)}</div><div class="c-body">{body_html}</div></div>'


def code_block(text):
    return f'<pre class="code"><code>{esc(text)}</code></pre>'


def diff_block(lines):
    out = []
    for line in lines:
        kind = "add" if line.startswith("+") else "del" if line.startswith("-") else "ctx"
        out.append(f'<span class="d-{kind}">{esc(line) or "&nbsp;"}</span>')
    return f'<pre class="code diff"><code>{"".join(out)}</code></pre>'


def figure(img_html, caption, cls="fig"):
    return f'<figure class="{cls}">{img_html}<figcaption>{m(caption)}</figcaption></figure>'


def kpi(value, label, tone):
    return f'<div class="kpi k-{tone}"><div class="k-val">{esc(value)}</div><div class="k-lbl">{m(label)}</div></div>'


def progress(n, total, tool):
    dots = "".join(f'<span class="pd pd-{"now" if i == n else "done"} t-{tool}">{i}</span>' for i in range(1, total + 1))
    return f'<div class="progress">{dots}</div>'


def head(letter, eyebrow, title, lead, tool, n, total):
    return (
        f'<header class="step-head t-{tool}"><div class="sh-num">{letter}</div>'
        f'<div class="sh-txt"><div class="sh-eyebrow">{esc(eyebrow)}</div><h2>{esc(title)}</h2></div>{progress(n, total, tool)}</header>'
        f'<p class="sh-lead">{m(lead)}</p>'
    )


def strip(items):
    cells = "".join(f'<div class="st-cell"><div class="st-k">{esc(k)}</div><div class="st-v">{m(v)}</div></div>' for k, v in items)
    return f'<div class="strip">{cells}</div>'


def page(eyebrow, title, body, lead=None):
    return (
        f'<section class="page"><div class="eyebrow">{esc(eyebrow)}</div><h1 class="h-page">{esc(title)}</h1>'
        + (f'<p class="lead">{m(lead)}</p>' if lead else "")
        + body
        + "</section>"
    )


# ----------------------------------------------------------------------------------------------
# Cover hero (vector)
# ----------------------------------------------------------------------------------------------
def smooth(pts, per=14, points=False):
    d = f"M{pts[0][0]:.2f},{pts[0][1]:.2f}"
    out = []
    for i in range(len(pts) - 1):
        p0 = pts[i - 1] if i > 0 else pts[i]
        p1, p2 = pts[i], pts[i + 1]
        p3 = pts[i + 2] if i + 2 < len(pts) else p2
        c1 = (p1[0] + (p2[0] - p0[0]) / 6, p1[1] + (p2[1] - p0[1]) / 6)
        c2 = (p2[0] - (p3[0] - p1[0]) / 6, p2[1] - (p3[1] - p1[1]) / 6)
        d += f" C{c1[0]:.2f},{c1[1]:.2f} {c2[0]:.2f},{c2[1]:.2f} {p2[0]:.2f},{p2[1]:.2f}"
        for k in range(per):
            t = k / per
            u = 1 - t
            out.append((u**3 * p1[0] + 3 * u * u * t * c1[0] + 3 * u * t * t * c2[0] + t**3 * p2[0], u**3 * p1[1] + 3 * u * u * t * c1[1] + 3 * u * t * t * c2[1] + t**3 * p2[1]))
    return out if points else d


def hero_svg():
    w, h = 176, 150
    nodes = [(26, 124), (68, 112), (110, 118), (152, 98)]
    labels = [("Discover", "Week 1", "catalyst"), ("Build", "Weeks 2 and 3", "modernize"), ("Rehearse", "Week 4", "skills"), ("Cut over", "Weeks 4 and 5", "partner")]
    rings = "".join(f'<circle cx="150" cy="26" r="{r}" fill="none" stroke="#ffffff" stroke-opacity="{o}" stroke-width=".28"/>' for r, o in ((16, .22), (30, .17), (44, .13), (58, .10), (72, .08), (86, .06), (100, .05)))
    tiles = ""
    for r, row in enumerate([[1, 0, 1, 1], [0, 1, 1, 0], [1, 1, 0, 1]]):
        for c, on in enumerate(row):
            tiles += f'<rect x="{123 + c * 12}" y="{12 + r * 12}" width="9" height="9" rx="2.2" fill="#ffffff" fill-opacity="{.20 if on else .06}" stroke="#ffffff" stroke-opacity=".28" stroke-width=".25"/>'
    grid = "".join(f'<line x1="0" y1="{y}" x2="{w}" y2="{y}" stroke="#ffffff" stroke-opacity=".07" stroke-width=".2"/>' for y in range(84, 150, 6))
    grid += "".join(f'<line x1="{x}" y1="84" x2="{x}" y2="{h}" stroke="#ffffff" stroke-opacity=".07" stroke-width=".2"/>' for x in range(0, w + 1, 12))
    rnd = random.Random(7)
    dots = ""
    for x, y in smooth(nodes, points=True):
        for _ in range(2):
            dots += f'<circle cx="{x + rnd.uniform(-1.2, 1.2):.2f}" cy="{y + rnd.uniform(-9, 9):.2f}" r="{rnd.choice((.25, .35, .5, .7, .9))}" fill="#ffffff" fill-opacity="{rnd.uniform(.18, .75):.2f}"/>'
    path = smooth(nodes)
    ns = ""
    for i, ((x, y), (name, when, tool)) in enumerate(zip(nodes, labels), start=1):
        ns += (
            f'<circle cx="{x}" cy="{y}" r="7.4" fill="#ffffff" fill-opacity=".16"/><circle cx="{x}" cy="{y}" r="5.3" fill="#ffffff"/>'
            f'<text x="{x}" y="{y + 2.15}" text-anchor="middle" font-family="Segoe UI Variable Display, Segoe UI, sans-serif" font-weight="700" font-size="6.4" fill="{TOOL[tool]}">{i}</text>'
            f'<text x="{x}" y="{y + 13.2}" text-anchor="middle" font-family="Segoe UI Variable Text, Segoe UI, sans-serif" font-weight="600" font-size="3.8" fill="#ffffff">{esc(name)}</text>'
            f'<text x="{x}" y="{y + 17.6}" text-anchor="middle" font-family="Segoe UI Variable Text, Segoe UI, sans-serif" font-size="3" fill="#cfe6fb">{esc(when)}</text>'
        )
    return (
        f'<svg class="hero-art" viewBox="0 0 {w} {h}" width="{w}mm" height="{h}mm" xmlns="http://www.w3.org/2000/svg" aria-hidden="true"><defs>'
        '<linearGradient id="hg" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="#1a7fd4"/><stop offset=".55" stop-color="#0d5ba6"/><stop offset="1" stop-color="#0a3d78"/></linearGradient>'
        '<radialGradient id="hglow" cx="150" cy="26" r="84" gradientUnits="userSpaceOnUse"><stop offset="0" stop-color="#8fd0ff" stop-opacity=".55"/><stop offset="1" stop-color="#8fd0ff" stop-opacity="0"/></radialGradient>'
        '<linearGradient id="hline" x1="0" y1="0" x2="1" y2="0"><stop offset="0" stop-color="#ffffff" stop-opacity=".35"/><stop offset="1" stop-color="#ffffff" stop-opacity=".9"/></linearGradient></defs>'
        f'<rect width="{w}" height="{h}" fill="url(#hg)"/><rect width="{w}" height="{h}" fill="url(#hglow)"/>{rings}{grid}{tiles}'
        f'<path d="{path}" fill="none" stroke="url(#hline)" stroke-width="1.1" stroke-linecap="round" stroke-dasharray="0.1 2.4"/>'
        f'<path d="{path}" fill="none" stroke="#ffffff" stroke-opacity=".5" stroke-width=".35"/>{dots}{ns}</svg>'
    )


# ----------------------------------------------------------------------------------------------
# Styles (the Fluent 2 editorial system of build-report-pdf.py)
# ----------------------------------------------------------------------------------------------
CSS = r"""
@page {
  size: A4;
  margin: 23mm 17mm 20mm 17mm;
  @top-left { content: "CONTOSO ORDERS  \00B7  SQL SERVER 2014 TO AZURE"; width: 50%; font: 600 6.8pt "Segoe UI", sans-serif; letter-spacing: .09em; color: #616161; vertical-align: bottom; padding-bottom: 3mm; border-bottom: .6pt solid #d1d1d1; }
  @top-right { content: "PARTNER MIGRATION PLAN  \00B7  5 DECEMBER 2026"; width: 50%; font: 600 6.8pt "Segoe UI", sans-serif; letter-spacing: .09em; color: #616161; text-align: right; vertical-align: bottom; padding-bottom: 3mm; border-bottom: .6pt solid #d1d1d1; }
  @bottom-left { content: "Azure Catalyst  \00B7  Modernize CLI  \00B7  SQL migration skills"; font: 7pt "Segoe UI", sans-serif; color: #707070; vertical-align: top; padding-top: 4mm; }
  @bottom-right { content: "Page " counter(page) " of " counter(pages); font: 600 7pt "Segoe UI", sans-serif; color: #424242; vertical-align: top; padding-top: 4mm; }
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
  --ink: #1f1f1f; --ink2: #424242; --ink3: #616161; --ink4: #707070;
  --line: #e0e0e0; --line2: #cfcfcf; --bg2: #f7f9fb; --bg3: #f0f3f6;
  --brand: #0f6cbd; --brand-dark: #0a4f94; --brand-tint: #ebf3fc; --brand-line: #b4d6fa;
  --catalyst: #0f6cbd; --modernize: #24292f; --skills: #037579; --partner: #107c10;
  --ok: #0e700e; --ok-tint: #e9f6e9; --ok-line: #9fd89f;
  --warn: #8a4b00; --warn-tint: #fff4ce; --warn-line: #f2d98a;
  --err: #a4262c; --err-tint: #fdeaec; --err-line: #eeacb2;
  --purple: #5c2d91; --purple-tint: #f4effa; --purple-line: #d9c9f0;
}
* { box-sizing: border-box; -webkit-print-color-adjust: exact; print-color-adjust: exact; }
html { font-size: 10pt; }
body { margin: 0; font: 9pt/1.5 var(--font); color: var(--ink2); background: #fff; }
h1, h2, h3, h4 { font-family: var(--display); color: var(--ink); margin: 0; font-weight: 600; }
p { margin: 0 0 2.4mm; }
code { font: 7.4pt/1.4 var(--mono); background: var(--bg3); padding: .15mm 1mm; border-radius: .8mm; color: #2b2b2b; overflow-wrap: anywhere; }
strong { color: var(--ink); font-weight: 600; }
a.lnk { color: var(--brand); text-decoration: underline; text-decoration-thickness: .4pt; }
.page { break-before: page; }

/* Cover */
.cover { position: relative; width: 210mm; height: 296.4mm; overflow: hidden; padding: 15mm 17mm 12mm; display: flex; flex-direction: column; background: linear-gradient(180deg, #ffffff 0%, #f6f9fd 100%); }
.cv-top { display: flex; align-items: center; justify-content: space-between; margin-bottom: 7mm; font: 700 7.4pt var(--font); letter-spacing: .14em; text-transform: uppercase; color: var(--ink3); }
.cv-brand { display: flex; align-items: center; gap: 3mm; }
.cv-mark { display: grid; grid-template-columns: 2.7mm 2.7mm; gap: .7mm; }
.cv-mark i { display: block; width: 2.7mm; height: 2.7mm; border-radius: .6mm; }
.cv-hero { position: relative; width: 176mm; height: 150mm; border-radius: 3.2mm; overflow: hidden; box-shadow: 0 1.2mm 4mm rgba(10, 61, 120, .22); }
.hero-art { position: absolute; inset: 0; display: block; }
.cv-hero-text { position: relative; z-index: 1; padding: 11mm 12mm 0; max-width: 150mm; color: #fff; }
.cv-eyebrow { font: 700 7.4pt var(--font); letter-spacing: .16em; text-transform: uppercase; color: #cfe6fb; margin-bottom: 3.4mm; }
.cv-title { font: 700 29pt/1.08 var(--display); letter-spacing: -.02em; color: #fff; margin: 0 0 4.4mm; white-space: nowrap; }
.cv-sub { font: 400 10.6pt/1.48 var(--font); color: #e6f2fd; margin: 0; max-width: 112mm; }
.cv-meta { display: grid; grid-template-columns: repeat(4, 1fr); margin: 7mm 0 6mm; border-top: .7pt solid var(--line2); border-bottom: .7pt solid var(--line2); }
.cv-meta > div { padding: 3mm 3.4mm 3.2mm; border-left: .5pt solid var(--line); }
.cv-meta > div:first-child { border-left: 0; padding-left: 0; }
.cv-meta .mk { font: 700 6.6pt var(--font); letter-spacing: .12em; text-transform: uppercase; color: var(--brand); margin-bottom: 1mm; }
.cv-meta .mv { font: 600 9pt/1.3 var(--display); color: var(--ink); margin-bottom: .6mm; }
.cv-meta .ms { font-size: 7.2pt; line-height: 1.35; color: var(--ink3); }
.cv-kpis { display: grid; grid-template-columns: repeat(4, 1fr); gap: 3.2mm; }
.cv-foot { margin-top: auto; padding-top: 5mm; display: flex; align-items: flex-end; justify-content: space-between; gap: 8mm; font-size: 7.2pt; line-height: 1.45; color: var(--ink3); }
.cv-tools { display: flex; gap: 3.2mm; flex-wrap: wrap; }
.cv-tool { display: inline-flex; align-items: center; gap: 1.6mm; font: 600 7.4pt var(--font); color: var(--ink2); }
.cv-tool i { width: 2.4mm; height: 2.4mm; border-radius: 50%; display: block; }
.cv-note { max-width: 84mm; text-align: right; }
.cv-toc { margin-top: 6mm; display: grid; grid-template-columns: repeat(7, 1fr); border-top: .7pt solid var(--line2); }
.cv-toc div { padding: 2.4mm 2mm 0 0; font-size: 7pt; line-height: 1.3; color: var(--ink2); }
.cv-toc b { display: block; font: 700 10.5pt var(--display); color: var(--brand); margin-bottom: .6mm; }
.kpi { position: relative; padding: 4.6mm 3.6mm 3.4mm; background: #fff; border: .6pt solid var(--line); border-radius: 2.2mm; box-shadow: 0 .4mm 1.2mm rgba(0, 0, 0, .05); overflow: hidden; }
.kpi::before { content: ""; position: absolute; left: 0; right: 0; top: 0; height: 1.3mm; background: var(--kc, var(--brand)); }
.k-val { font: 700 21pt/1 var(--display); letter-spacing: -.02em; color: var(--kc, var(--brand)); margin-bottom: 1.8mm; white-space: nowrap; }
.k-lbl { font-size: 7.6pt; line-height: 1.38; color: var(--ink2); }
.k-blue { --kc: #0f6cbd; } .k-teal { --kc: #037579; } .k-green { --kc: #0e700e; } .k-purple { --kc: #5c2d91; }

/* Page furniture */
.eyebrow { font: 700 7.2pt var(--font); letter-spacing: .15em; text-transform: uppercase; color: var(--brand); margin: 0 0 1.6mm; }
.h-page { font: 700 21pt/1.1 var(--display); letter-spacing: -.015em; color: var(--ink); margin: 0 0 3.4mm; max-width: 170mm; }
.lead { font: 400 10.4pt/1.5 var(--font); color: var(--ink2); margin: 0 0 3mm; }
h3.cap { font: 700 7.2pt var(--font); letter-spacing: .12em; text-transform: uppercase; color: var(--ink3); margin: 3.6mm 0 1.6mm; }
.two { display: grid; grid-template-columns: 1fr 1fr; gap: 6mm; align-items: start; }
.mt { margin-top: 3mm; }
.step-head { display: flex; align-items: center; gap: 4mm; padding-bottom: 3.2mm; border-bottom: .8pt solid var(--tc); margin-bottom: 3.2mm; }
.t-catalyst { --tc: var(--catalyst); --tt: #ebf3fc; } .t-modernize { --tc: var(--modernize); --tt: #eef0f2; } .t-skills { --tc: var(--skills); --tt: #e3f5f4; } .t-partner { --tc: var(--partner); --tt: #e9f6e9; }
.sh-num { flex: none; width: 13mm; height: 13mm; display: grid; place-items: center; border-radius: 3mm; background: var(--tc); color: #fff; font: 700 20pt/1 var(--display); }
.sh-txt { flex: 1; min-width: 0; }
.sh-eyebrow { font: 700 7pt var(--font); letter-spacing: .13em; text-transform: uppercase; color: var(--tc); margin-bottom: .8mm; }
.step-head h2 { font: 700 19pt/1.1 var(--display); letter-spacing: -.012em; }
.progress { display: flex; gap: 1.1mm; flex: none; }
.pd { width: 5mm; height: 5mm; display: grid; place-items: center; border-radius: 50%; font: 700 6.4pt/1 var(--display); border: .6pt solid var(--line2); color: var(--ink4); background: #fff; }
.pd-done { background: var(--tt); border-color: transparent; color: var(--tc); }
.pd-now { background: var(--tc); border-color: var(--tc); color: #fff; box-shadow: 0 0 0 .7mm var(--tt); }
.sh-lead { font: 400 10pt/1.5 var(--font); color: var(--ink2); margin: 0 0 3mm; }
.strip { display: grid; grid-template-columns: 1.3fr 1.5fr 1.2fr 1.3fr; border: .7pt solid var(--line2); border-radius: 2mm; background: var(--bg2); margin-bottom: 3.4mm; overflow: hidden; }
.st-cell { padding: 2mm 3mm 2.2mm; border-left: .5pt solid var(--line); }
.st-cell:first-child { border-left: 0; box-shadow: inset 1mm 0 0 var(--brand); padding-left: 4mm; }
.st-k { font: 700 6.2pt var(--font); letter-spacing: .12em; text-transform: uppercase; color: var(--ink4); margin-bottom: .5mm; }
.st-v { font: 600 8.2pt/1.3 var(--font); color: var(--ink); }

/* Tables */
.tbl { width: 100%; border-collapse: collapse; margin: 0 0 3mm; font-size: 8pt; line-height: 1.36; table-layout: fixed; }
.tbl th { text-align: left; font: 700 6.2pt var(--font); letter-spacing: .09em; text-transform: uppercase; color: var(--ink3); padding: 1.5mm 2mm 1.3mm; border-bottom: 1pt solid var(--ink); vertical-align: bottom; }
.tbl td { padding: 1.3mm 2mm; border-bottom: .5pt solid var(--line); vertical-align: top; overflow-wrap: anywhere; }
.tbl tbody tr:nth-child(even) td { background: #f8fafc; }
.tbl tr { break-inside: avoid; }
.tbl td:first-child { color: var(--ink); }
.tbl.keyfirst td:first-child { font-weight: 600; }
.tbl.dense { font-size: 7.2pt; line-height: 1.32; }
.tbl.dense td { padding: .9mm 1.6mm; }
.tbl.dense th { padding: 1.2mm 1.6mm 1mm; }
.tbl.dense code { font-size: 6.4pt; }
.tbl.tiny { font-size: 6.8pt; line-height: 1.3; }
.tbl.tiny td { padding: .8mm 1.4mm; }
.tbl.tiny code { font-size: 6pt; }
.tbl.raci td, .tbl.raci th { text-align: center; } .tbl.raci td:first-child, .tbl.raci th:first-child { text-align: left; }
.pill { display: inline-block; padding: .2mm 1.8mm .25mm; border-radius: 99mm; font: 600 6.6pt/1.35 var(--font); white-space: nowrap; border: .5pt solid transparent; }
.p-ok { background: var(--ok-tint); color: var(--ok); border-color: var(--ok-line); }
.p-warn { background: var(--warn-tint); color: var(--warn); border-color: var(--warn-line); }
.p-err { background: var(--err-tint); color: var(--err); border-color: var(--err-line); }
.p-info { background: var(--brand-tint); color: var(--brand-dark); border-color: var(--brand-line); }
.p-mute { background: var(--bg3); color: var(--ink3); border-color: var(--line); }
.p-purple { background: var(--purple-tint); color: var(--purple); border-color: var(--purple-line); }

/* Callouts */
.callout { break-inside: avoid; margin: 0 0 3.4mm; padding: 2.4mm 3.4mm 2.6mm 4mm; border: .6pt solid var(--cl); border-left: 1.4mm solid var(--cc); border-radius: 0 2mm 2mm 0; background: var(--ct); }
.c-title { font: 700 6.8pt var(--font); letter-spacing: .12em; text-transform: uppercase; color: var(--cc); margin-bottom: 1mm; }
.c-body { font-size: 8.4pt; line-height: 1.46; color: var(--ink2); }
.c-body p { margin: 0 0 1.4mm; } .c-body p:last-child { margin-bottom: 0; }
.c-note { --cc: var(--brand); --ct: var(--brand-tint); --cl: var(--brand-line); }
.c-important { --cc: var(--purple); --ct: var(--purple-tint); --cl: var(--purple-line); }
.c-warning { --cc: #b4470a; --ct: #fff7f0; --cl: #fdcfb4; }
.c-success { --cc: var(--ok); --ct: var(--ok-tint); --cl: var(--ok-line); }

/* Code */
.code { margin: 0 0 3mm; padding: 2mm 3mm; background: #f6f8fa; border: .6pt solid var(--line); border-radius: 1.8mm; font: 6.8pt/1.45 var(--mono); color: #24292f; white-space: pre-wrap; overflow-wrap: anywhere; break-inside: avoid; }
.code code { font: inherit; background: none; padding: 0; }
.diff .d-add, .diff .d-del, .diff .d-ctx { display: block; margin: 0 -3mm; padding: 0 3mm; }
.diff .d-add { background: #e3f4e3; color: #0b5d0b; } .diff .d-del { background: #fbe4e6; color: #8e0c18; }

/* Figures */
.fig { margin: 0 0 3.2mm; padding: 2.6mm 3mm 2mm; border: .6pt solid var(--line); border-radius: 2.4mm; background: #fff; box-shadow: 0 .4mm 1.4mm rgba(0, 0, 0, .05); break-inside: avoid; }
.fig img { display: block; width: 100%; height: auto; }
.fig figcaption { margin-top: 1.6mm; font-size: 7.2pt; color: var(--ink3); text-align: center; }
.fig.narrow { width: 70%; margin-left: auto; margin-right: auto; }

/* Cards, problems, decisions */
.cards3 { display: grid; grid-template-columns: repeat(3, 1fr); gap: 3.4mm; margin: 0 0 3.4mm; }
.card { break-inside: avoid; padding: 3.2mm 3.4mm; background: #fff; border: .6pt solid var(--line); border-top: 1.3mm solid var(--tc, var(--brand)); border-radius: 2mm; box-shadow: 0 .4mm 1.2mm rgba(0, 0, 0, .05); }
.card h4 { font: 700 9.6pt/1.2 var(--display); color: var(--ink); margin-bottom: .6mm; }
.card .steps { font: 700 6.2pt var(--font); letter-spacing: .12em; text-transform: uppercase; color: var(--tc, var(--brand)); margin-bottom: 1.8mm; }
.card dl { margin: 0; }
.card dt { font: 700 6.2pt var(--font); letter-spacing: .1em; text-transform: uppercase; color: var(--ink4); margin: 1.6mm 0 .4mm; }
.card dd { margin: 0; font-size: 7.8pt; line-height: 1.4; color: var(--ink2); }
.card dd.doc { font: 5.8pt/1.4 var(--mono); overflow-wrap: anywhere; }
.card dd.doc a { color: var(--brand); text-decoration: underline; text-decoration-thickness: .4pt; }
.problems { display: grid; grid-template-columns: repeat(3, 1fr); gap: 3mm; margin: 0 0 3.4mm; }
.problem { padding: 2.8mm 3mm; background: #fff; border: .6pt solid var(--line); border-radius: 2mm; break-inside: avoid; }
.problem .pn { display: inline-grid; place-items: center; width: 5.2mm; height: 5.2mm; border-radius: 50%; background: #d13438; color: #fff; font: 700 7.6pt/1 var(--display); margin-bottom: 1.4mm; }
.problem h4 { font: 700 9pt/1.25 var(--display); margin-bottom: .8mm; }
.problem p { margin: 0; font-size: 7.9pt; line-height: 1.4; }
.decide { display: grid; grid-template-columns: repeat(4, 1fr); border: .7pt solid var(--line2); border-radius: 2mm; background: var(--bg2); margin: 0 0 3.4mm; overflow: hidden; }
.decide > div { padding: 2.4mm 3mm; border-left: .5pt solid var(--line); }
.decide > div:first-child { border-left: 0; }
.decide .dk { font: 700 6.2pt var(--font); letter-spacing: .12em; text-transform: uppercase; color: var(--brand); margin-bottom: .8mm; }
.decide .dv { font: 600 8.2pt/1.3 var(--font); color: var(--ink); }
.cchips { margin: 0 0 3mm; }
.cchip { display: inline-block; margin: 0 1.4mm 1.2mm 0; padding: .5mm 2.4mm; border-radius: 99mm; font: 600 7pt/1.4 var(--font); border: .5pt solid transparent; }
.cchip b { font: 700 8pt var(--display); margin-right: .6mm; }
.ol { margin: 0 0 3mm; padding-left: 5mm; font-size: 8.4pt; line-height: 1.45; }
.ol li { margin-bottom: .8mm; }
.sig td { height: 8mm; }
.docfoot { margin-top: 3mm; padding-top: 2.4mm; border-top: .6pt solid var(--line); font-size: 7.2pt; color: var(--ink3); }
"""


# ----------------------------------------------------------------------------------------------
# Data shared by several pages
# ----------------------------------------------------------------------------------------------
# id, short title, owner role, evidence, what to close before production Go
COMMON = [
    ("COM-001", "Exact source version, build, edition, OS, location", "DBA", "Version and build query, sanitized inventory export", [], "Record build, edition, OS. Confirm Express as a DMS backup source and the ESU status"),
    ("COM-002", "Feature and instance-object inventory", "DBA", "Assessment export plus signed exception list", ["EV-001", "EV-002"], "Re-run on production, add the 17 logins by type. Signed exception list stays open"),
    ("COM-003", "Region, tier, sizing, capacity", "Cloud", "Approved sizing record, quota evidence", ["EV-004"], "Size the General Purpose tier from the 7-day baseline. Confirm region availability"),
    ("COM-004", "Least-privilege source, target, Azure roles", "Sec", "Sanitized role and permission export", ["EV-005", "EV-006"], "Export database permissions, finish the least-privilege review, type the target permissions"),
    ("COM-005", "Routing, DNS, firewall validation", "Cloud", "Timestamped tests from each hop", ["EV-007", "EV-008", "EV-015", "EV-016"], "Repeat from the production appliance, the DMS path and App Service"),
    ("COM-006", "Encryption and key inventory", "Sec, DBA", "Certificate metadata, escrow reference, test restore, never private keys", ["EV-010"], "Record backup encryption and Always Encrypted status. TDE is off"),
    ("COM-007", "Performance baseline and change rate", "DBA", "Query Store or DMV baseline, measured transfer test", ["EV-011", "EV-014", "EV-015"], "7-day baseline in Catalyst and a true peak change rate. 130 orders in 24 hours is a daily total"),
    ("COM-008", "Downtime, RPO, RTO, go/no-go authority", "Lead", "Approved cutover acceptance criteria", ["EV-013", "EV-020"], "Restate RPO as a duration. Approve acceptance criteria and the Go/No-Go authority"),
    ("COM-009", "Connection, driver, application dependencies", "App", "Dependency map, owner-approved switch plan", ["EV-003", "EV-006", "EV-016", "EV-019"], "Type the authentication model, finish the map, approve the switch plan, move the login to managed identity"),
    ("COM-010", "Technical and business validation", "DBA", "Approved test plan, expected results, sign-off roles", ["EV-017", "EV-020"], "Approved test plan stays open. Re-run on production data"),
    ("COM-011", "Rollback method and decision point", "Lead", "Rehearsed rollback runbook, signed decision matrix", ["EV-018", "EV-020"], "Signed decision matrix stays open. Rehearse again in week 4"),
    ("COM-012", "Owners and evidence register (not blocking)", "Lead", "Action register and evidence index", ["EV-020"], "Keep the register current through hypercare"),
]
PATH = [
    ("P23-001", "Provision target instance, tier, vCores, subnet", "Cloud", "`az sql mi show` returning `Succeeded`, tier, vCores, subnet", ["EV-004"], "Provision production. The first instance in a subnet needs about 2 hours"),
    ("P23-002", "Compatibility assessment, zero blocking findings", "DBA", "Report with zero blocking findings, instance-level T-SQL applied", ["EV-001", "EV-002"], "Resolve the `TraceFlags` warning, record zero blocking findings, apply the T-SQL"),
    ("P23-003", "Source sysadmin and migration-account roles", "Sec", "`IS_SRVROLEMEMBER('sysadmin')` returning 1, `az role assignment list`", ["EV-005", "EV-009"], "Repeat on production. EV-005 covers the migration identity only"),
    ("P23-004", "One backup per file, Blob or SMB grant", "Cloud", "`RESTORE HEADERONLY` one set per file, storage IAM export", ["EV-005", "EV-010", "EV-014"], "Export the storage grant for the SQL Server service account. Run the HTTPS upload test"),
    ("P23-005", "Self-hosted integration runtime for SMB", "Cloud", "Runtime Running, `Test-NetConnection` on TCP 443 and 445", [], "Applies only if SMB staging replaces Blob"),
    ("P23-006", "Register `Microsoft.DataMigration`", "Cloud", "`az provider show` returning `Registered`", ["EV-012"], "Register on the production subscription"),
    ("P23-007", "TDE certificate migration", "DBA", "`sys.certificates` on the target before the migration", [], "Reopen only if TDE is enabled"),
    ("P23-008", "Outage window counted from migration start", "Lead", "Signed change request, restore duration from a dry run", ["EV-015"], "Sign the change request, sized from the timed rehearsals"),
    ("P23-009", "Integration runtime auto-update (not blocking)", "Cloud", "Auto-update setting export", [], "Applies only with a self-hosted runtime"),
]


def register_rows(rows):
    base, ev = statuses("03-prerequisite-plan.json"), statuses("03-prerequisite-plan-with-evidence.json")
    evidence = {e["id"]: e for e in (_json("03-evidence/evidence.json") or [])}
    out = []
    for pid, title, owner, need, evs, close in rows:
        shas = []
        for e in evs:
            ref = evidence.get(e, {}).get("reference", "")
            sha = re.search(r"sha256:([0-9a-f]{64})", ref)
            tag = f"{e} <code>{sha.group(1)[:8]}</code>" if sha else e
            if evidence.get(e, {}).get("status") == "reported":
                tag += " (reported)"
            shas.append(tag)
        evtxt = need + ("<br>" + ", ".join(shas) if shas else "")
        out.append([f"`{pid}`", title, owner, evtxt, spill(base[pid]["status"]), spill(ev[pid]["status"]), close])
    return out


REG_HEAD = ["ID", "Prerequisite", "Owner", "Required evidence, sha256", "Baseline", "Ref. run", "Close before production Go"]
REG_W = ["14mm", "29mm", "11mm", "42mm", "15mm", "15mm", "50mm"]


# ----------------------------------------------------------------------------------------------
# Pages
# ----------------------------------------------------------------------------------------------
SECTIONS = [
    ("2", "Executive mandate"),
    ("3 to 4", "Baseline and architecture"),
    ("5 to 6", "Target and method"),
    ("7", "Master schedule"),
    ("8 to 9", "Prerequisites, Go/No-Go"),
    ("10 to 12", "Workstream playbooks"),
    ("13 to 14", "Risks, rollback, sign-off"),
]


def page_cover():
    mark = "".join(f'<i style="background:{c}"></i>' for c in ("#0f6cbd", "#24292f", "#037579", "#c8c6c4"))
    meta = [
        ("Source", "CONTOSO-SQL14", "Windows Server 2019, SQL Server 2014 SP3 Express, IIS 10"),
        ("Target", "SQL Managed Instance and App Service", "Entra only, private VNets, Sweden Central"),
        ("Method", "Azure DMS offline", "Path P23, control plane azure-migrate"),
        ("Delivery", "5 weeks, 4 phases", "Sunday offline window, Contoso signs the Go"),
    ]
    meta_html = "".join(f'<div><div class="mk">{k}</div><div class="mv">{esc(v)}</div><div class="ms">{esc(s)}</div></div>' for k, v, s in meta)
    kpis = (
        kpi("1 h", "Sunday offline window, benchmarked at 8 min 47 s of downtime", "blue")
        + kpi("12 min 45 s", "Benchmark freeze to validated. Plan target under 15 minutes", "teal")
        + kpi("RPO 0", "RTO 1 hour, rollback deadline 30 minutes into the window", "green")
        + kpi("21", "Prerequisites in the Go/No-Go register, 10 still open on the reference run", "purple")
    )
    tools = "".join(f'<span class="cv-tool"><i style="background:{TOOL[k]}"></i>{TOOL_NAMES[k]}</span>' for k in ("catalyst", "modernize", "skills", "partner"))
    toc = "".join(f"<div><b>{esc(p)}</b>{esc(t)}</div>" for p, t in SECTIONS)
    return f"""
<section class="cover">
  <div class="cv-top"><div class="cv-brand"><span class="cv-mark">{mark}</span>Partner delivery handover &nbsp;·&nbsp; Azure migration</div><div>December 2026</div></div>
  <div class="cv-hero">{hero_svg()}
    <div class="cv-hero-text">
      <div class="cv-eyebrow">Contoso Orders &nbsp;·&nbsp; Global project migration plan</div>
      <h1 class="cv-title">From SQL Server 2014<br>to Azure PaaS</h1>
      <p class="cv-sub">The plan for the partner that executes the whole migration: two databases and a website move to Azure SQL Managed Instance and App Service in five weeks, with one Sunday offline window.</p>
    </div>
  </div>
  <div class="cv-meta">{meta_html}</div>
  <div class="cv-kpis">{kpis}</div>
  <div class="cv-toc">{toc}</div>
  <div class="cv-foot"><div class="cv-tools">{tools}</div><div class="cv-note">Contoso is a fictional customer. Figures marked benchmark come from the reference run of 5 December 2026. The partner's rehearsals replace them with production measurements.</div></div>
</section>"""


def page_mandate():
    targets = [
        ["Offline window", "Sunday, up to 1 hour. Benchmark 8 min 47 s of downtime, 12 min 45 s freeze to validated. Plan target: under 15 minutes freeze to validated"],
        ["RPO", "0. The source is frozen before the final backup, so no order is lost"],
        ["RTO", "1 hour, on Azure or back on the old server after a rollback"],
        ["Rollback deadline", "30 minutes into the window. Restore or validation not green means roll back"],
        ["Secrets", "Zero passwords, storage keys or SAS tokens in code, configuration or storage"],
        ["Network", "Private VNets. No public endpoint on SQL Managed Instance, storage through a private endpoint, Entra authentication only"],
        ["Schedule", "5 weeks, 4 phases. Cutover on the Sunday that closes week 4, then validation sign-off and hypercare"],
    ]

    def card(tool, name, role, owner, url):
        return (
            f'<div class="card" style="--tc:{TOOL[tool]}"><h4>{esc(name)}</h4><div class="steps">{esc(owner)}</div><dl>'
            f'<dt>Role in this plan</dt><dd>{m(role)}</dd><dt>Documentation</dt><dd class="doc"><a href="{esc(url)}">{esc(url)}</a></dd></dl></div>'
        )

    cards = (
        card("catalyst", "Azure Catalyst", "Discovery, Azure SQL and IIS assessments, migration waves, Azure DMS offline", "Azure Migrate", URL_CATALYST)
        + card("modernize", "Modernize CLI", "Reads the website code and changes it for the Azure target", "GitHub Copilot", URL_MODERNIZE)
        + card("skills", "SQL migration skills", "Pick the target and method, gate the Go, validate the data after cutover", "microsoft-sql-migration", URL_SKILLS)
    )
    body = f"""
  <p>Contoso Orders is an ASP.NET MVC 5 website and two SQL Server 2014 Express databases on one private Windows Server 2019 machine. SQL Server 2014 left extended support in July 2024. The partner moves the databases to Azure SQL Managed Instance and the website to Azure App Service, owns every task from discovery to hypercare, and hands each phase back with evidence. The Contoso migration lead keeps one decision the partner cannot take: Go or No-Go.</p>
  <p>Everything here comes from the recommendation, the prerequisite plans, the code assessment and the architecture decisions of a reference run, the live cutover of 5 December 2026 on the demo estate. Figures marked benchmark come from it. The rehearsals of phase 3 replace them with measurements of the production estate.</p>
  <h3 class="cap">Delivery targets</h3>
  {table(["Target", "Value"], targets, cls="keyfirst", widths=["30mm", "146mm"])}
  <div class="two">
    <div><h3 class="cap" style="margin-top:0">In scope</h3><p class="small">Discovery and assessment with Azure Catalyst, the code work with Modernize CLI, the decision and the prerequisite gate with the SQL skills, the Azure landing zone, `ContosoOrders` and `ContosoArchive` moved together to one Managed Instance, the website moved to App Service, rehearsals, cutover, validation and hypercare.</p></div>
    <div><h3 class="cap" style="margin-top:0">Out of scope</h3><p class="small">A framework upgrade: ASP.NET MVC 5 stays on .NET Framework 4.7.2 in this wave, although Modernize CLI proposes .NET 10. A price estimate: the recommendation gives cost levers only until the tier is sized.</p></div>
  </div>
  <h3 class="cap">Three tools, three links</h3>
  <div class="cards3">{cards}</div>
  {callout("important", "Three rules the partner never bends", "<p>A rehearsal wave is never signed off. Go/No-Go is a human decision recorded by the Contoso migration lead. Validation runs before write traffic opens on Azure, with two passes.</p>")}"""
    return page("Executive mandate", "The partner owns the move from discovery to hypercare", body)


def page_baseline():
    src = [
        ["Server", "`CONTOSO-SQL14`: Windows Server 2019 Datacenter (10.0.17763), 2 cores, 3.9 GB of memory, 19 software items"],
        ["SQL Server", "Instance `MSSQLSERVER`, SQL Server 2014 SP3 Express, build 12.3.6024.0, out of support since July 2024, ESU status unknown. 2 user databases, 17 logins, not clustered, `SIMPLE` recovery, no TDE, mixed authentication"],
        ["Databases", "`ContosoOrders` and `ContosoArchive`, 6 MB each, compatibility level 120. 130 new orders in 24 hours on the reference estate"],
        ["Website", "IIS 10 serves `ContosoOrders` and Default Web Site, both .NET 4.7.03190. ASP.NET MVC 5 on .NET Framework 4.7.2"],
        ["Hidden dependencies", "View `dbo.vCustomerHistory` reads `ContosoArchive.dbo.ArchivedOrders` with a three-part name. Service Broker is enabled on both databases, inside the one instance"],
        ["Credential", "The website signs in as the SQL login `contoso_app`. The repository holds the placeholder `__APP_PASSWORD__`, and the real password sits in `Web.config` on the server"],
    ]
    cust = [
        ["Outage", "One planned offline window of up to 1 hour, on a Sunday"],
        ["Data loss, recovery", "RPO 0, the source is frozen before the last backup. RTO 1 hour"],
        ["Platform", "Fully managed PaaS for database and website, Sweden Central. No Kubernetes or VMware requirement"],
        ["Identity, scope", "Entra authentication only on the target. ASP.NET MVC 5 and .NET Framework 4.7.2 stay"],
        ["Go owner", "The migration lead decides the Go and runs the switch-over"],
    ]
    problems = (
        '<div class="problem"><div class="pn">1</div><h4>No security patches</h4><p>SQL Server 2014 SP3 Express left extended support in July 2024.</p></div>'
        '<div class="problem"><div class="pn">2</div><h4>A password in a file</h4><p>The website signs in with a SQL login whose password sits in `Web.config`.</p></div>'
        '<div class="problem"><div class="pn">3</div><h4>One shared server</h4><p>IIS and SQL Server share a machine, and a view joins the two databases.</p></div>'
    )
    body = f"""
  {table(["Layer", "What runs today"], src, cls="keyfirst dense", widths=["30mm", "146mm"])}
  {figure(diagram("architecture-before.svg", "Before: one server with IIS and SQL Server 2014 Express"), "Figure 1. Before: everything on one private server, with a plaintext password in `Web.config`.")}
  <div class="problems">{problems}</div>
  {callout("warning", "The trap", "<p>Two dependencies decide the target, and a code scan reports neither: the three-part-name view and Service Broker. Together they block Azure SQL Database as the workload stands. Catalyst rates it `ConditionallySuitable`, and the recommendation rules it `unsupported`. Both databases must land on the same Managed Instance.</p>")}
  <h3 class="cap">What Contoso asked for</h3>
  {table(["Topic", "Contoso's answer"], cust, cls="keyfirst dense", widths=["30mm", "146mm"])}"""
    return page("Workload baseline", "Two small databases with two hidden dependencies", body)


def page_architecture():
    res = [
        ["SQL Managed Instance", "Holds both databases, Entra only, no public endpoint", "General Purpose, 4 vCores, 64 GB on the reference estate. Production tier and vCores come from the 7-day baseline (`COM-003`, `COM-007`)"],
        ["App Service (Windows)", "Website with Entra Easy Auth and a system-assigned managed identity", "B1 plan on the reference estate, integrated with the Azure network"],
        ["Storage account", "Stages the backups", "Standard LRS, Entra only, `publicNetworkAccess: Disabled`, `allowSharedKeyAccess: false`, private endpoint and private DNS zone"],
        ["Azure DMS", "Offline migration into the Managed Instance", "Created through ARM. `Microsoft.DataMigration` registered on the subscription"],
        ["Catalyst project, appliance", "Discovery, assessments, waves", "Physical appliance, no Azure guest agent. Recommended size 8 vCPU and 32 GB"],
        ["Entra app registration", "Sign-in for the website", "Tenant accounts only, no secret"],
    ]
    body = f"""
  {figure(diagram("architecture-during.svg", "During the migration: appliance, Catalyst, backups and code, step by step"), "Figure 2. During: both networks stay private. The appliance and Catalyst discover, backups travel over a private path, and Azure DMS restores into the Managed Instance.", "fig narrow")}
  {figure(diagram("architecture-after.svg", "After: App Service and SQL Managed Instance on a private network"), "Figure 3. After: App Service with a managed identity reaches SQL Managed Instance over a private network.", "fig narrow")}
  {table(["Target resource", "Role", "Reference size and rule"], res, cls="keyfirst dense", widths=["34mm", "50mm", "92mm"])}
  <p class="small">Every page of the new website requires a Microsoft Entra sign-in, except the anonymous status page `/Home/Health`. Before the cutover the site shows a waiting page. The appliance reaches the server over WinRM (5985, 5986) and SQL (1433) and reaches Catalyst over outbound HTTPS. The website reaches the instance through network integration, and the server and the instance reach storage through its private endpoint.</p>"""
    return page("Before, during, after", "The target is private from the website to the database", body)


def page_decision():
    elig = [
        ["Azure SQL Managed Instance", pill("eligible_with_remediation", "warn"), "`DEPENDENCY-INVENTORY`", "Supports cross-database queries and same-instance Service Broker. Remediation: website login to managed identity, review the `TraceFlags` warning"],
        ["SQL Server on Azure VM", pill("eligible", "ok"), "`MANAGEMENT-MODEL`", "Nothing eliminates it. Ranked below Managed Instance because it contradicts the managed PaaS answer"],
        ["Azure SQL Database", pill("unsupported", "err"), "`DEPENDENCY-INVENTORY`", "The three-part-name view and Service Broker block it. A refactor would reopen it"],
        ["SQL database in Fabric", pill("unsupported", "err"), "`FABRIC-TARGET`", "Service Broker is not supported there, and the workload uses it"],
        ["Azure VMware Solution", pill("excluded_by_preference", "mute"), "`MANAGEMENT-MODEL`", "No VMware requirement was stated"],
        ["Arc-enabled SQL MI", pill("excluded_by_preference", "mute"), "`MANAGEMENT-MODEL`", "Managed PaaS chosen, no Kubernetes model"],
        ["SQL Server container", pill("excluded_by_preference", "mute"), "`MANAGEMENT-MODEL`", "A customer-operated engine conflicts with managed PaaS"],
        ["Arc in place", pill("excluded_by_preference", "mute"), "`ARC-IN-PLACE`", "The intent is to migrate now"],
    ]
    meth = [
        ["Azure DMS offline (`P23`)", pill("selected", "ok"), "Held at evaluation until the Blob upload path is tested and the `P23` prerequisites are in place (`DMS-MODE`, `BACKUP-BLOB-PATH`)"],
        ["Azure DMS online (`P24`)", pill("unavailable", "err"), "Needs `FULL` recovery and an unbroken log chain. Both databases are `SIMPLE`"],
        ["MI Link (`P08`)", pill("unavailable", "err"), "SQL Server 2014 is below the 2016 floor (`MI-LINK-VERSION`). Express is outside Enterprise, Standard, Developer (`MI-LINK-HOST`)"],
        ["Log Replay Service (`P09`)", pill("unavailable", "err"), "Needs `FULL` recovery and a continuous log chain"],
        ["Transactional replication (`P13`)", pill("unavailable", "err"), "Publisher must be SQL Server 2016 or later (`REPL-PUBLISHER`)"],
        ["Native backup and restore (`P10`)", pill("unknown", "warn"), "Simple and offline, but the stated orchestration is DMS. Not chosen"],
        ["BACPAC and SqlPackage (`P11`)", pill("unknown", "warn"), "Transport not stated, full-size import untested. Fallback"],
    ]
    body = f"""
  {strip([("Target", "Azure SQL Managed Instance, General Purpose indicated"), ("Method", "Azure DMS offline, path `P23`"), ("Control plane", "`azure-migrate`"), ("Status", "`provisional`, confidence `low`")])}
  <p>`recommend-migration-path` (knowledge base v3.15) evaluated the estate on 5 December 2026 from the Catalyst discovery and Azure SQL assessment `contoso-orders-sql-sql`, the Modernize CLI code report and the customer's answers. Managed PaaS is the stated model and the cross-database view with Service Broker rules out Azure SQL Database, so Managed Instance via offline DMS won. Catalyst agrees for its `PaaSPreferred` and `PaaSCentric` strategies. The status is `provisional` because no performance baseline exists, the upload path was untested and the window was unrehearsed. The partner re-runs the skill at the end of phase 1 on production inputs. The best alternative is SQL Server on Azure VM with native backup and restore. It wins if the Blob upload path is blocked and no other route to Managed Instance is proven, or if the managed PaaS requirement is withdrawn.</p>
  <h3 class="cap">Phase A eligibility</h3>
  {table(["Target", "Status", "Rule", "Reason"], elig, cls="dense", widths=["34mm", "36mm", "34mm", "72mm"])}
  <h3 class="cap">Methods weighed</h3>
  {table(["Method", "Status", "Reason"], meth, cls="dense", widths=["44mm", "24mm", "108mm"])}"""
    return page("Target and method decision", "Managed Instance by offline DMS, and why nothing else fits", body)


def page_unknowns():
    unk = [
        ["Performance baseline not measured", "Tier and vCores cannot be certified (`MI-TIER`)", "`COM-003`, `COM-007`: 7-day baseline, approved sizing record", "Week 2"],
        ["Blob upload path untested", "Holds the DMS staging route, native restore, BACPAC", "`P23-004`: HTTPS upload test at the largest database size, speed recorded", "Week 2"],
        ["Fit inside the 1 hour window", "Unproven", "`P23-008`, `COM-008`: timed rehearsals", "Week 4"],
        ["`TraceFlags` warning", "Could block Managed Instance if a flag is unsupported", "`P23-002`: list the flags, check support", "Week 2"],
        ["17 logins, types not stated", "DMS may skip Windows logins unless enabled", "`COM-002`, `COM-004`: inventory by type, remediation scripts", "Week 2"],
        ["Entra support in the data-access stack", "`System.Data.SqlClient` appears 31 times, which sets the size of the website change", "`COM-009`: Modernize CLI plan and execution", "Weeks 2 and 3"],
        ["Express as a DMS backup source", "The knowledge base does not address it. The reference run restored Express backups through DMS offline", "`COM-001`, `P23-002`: confirm in the first rehearsal", "Week 4"],
        ["SQL Server 2014 ESU enrolment", "Catalyst reports `Unknown`. ESU needs Azure Arc and runs to 13 July 2027 if the cutover slips", "`COM-001`: Contoso confirms cover until the cutover", "Week 1"],
        ["Website hosting target", "The recommendation covers the database only", "Closed here: App Service (Windows), kept on .NET Framework 4.7.2", "Week 1"],
        ["Managed Instance and DMS in Sweden Central", "Availability not verified for the production subscription", "`COM-003`: confirm and record", "Week 1"],
        ["Local OS access in `OrdersRepository.cs`", "Flagged by the code scan, not tied to SQL Server", "`COM-009`: Partner App Dev reads it during the Modernize CLI work", "Week 2"],
    ]
    assumptions = [
        "Both databases move together to one Managed Instance, so the cross-database view still resolves.",
        "No continuous log chain under `SIMPLE` recovery counts as `CHAIN_BROKEN`.",
        "Scope and size come from discovery: 2 user databases, the largest 6 MB.",
        "No CLR assemblies exist, so the CLR permission set does not apply.",
        "The website stays on ASP.NET MVC 5 and .NET Framework 4.7.2 in this wave.",
        "The Entra-only Managed Instance policy is firm, so the website moves to managed identity.",
        "The Catalyst `ConditionallySuitable` rating for Azure SQL Database does not override the rules.",
        "No cost estimate exists. Azure Hybrid Benefit applies only if Software Assurance is held, which is not stated.",
    ]
    body = f"""
  <h3 class="cap" style="margin-top:0">Eleven unknowns the partner must resolve</h3>
  {table(["Unknown", "Why it matters", "Closed by", "When"], unk, cls="dense", widths=["38mm", "54mm", "70mm", "14mm"])}
  <h3 class="cap">Eight assumptions the partner challenges against production data</h3>
  <ul class="ol">{"".join(f"<li>{m(a)}</li>" for a in assumptions)}</ul>
  {callout("warning", "Largest risk", "<p>The backup staging route to Azure Blob is untested and the one-hour Sunday window is unrehearsed. A failed upload or a long rehearsal would push the cutover past its window. Weeks 2 and 4 retire both.</p>")}"""
    return page("Target and method decision", "What the recommendation left open", body)


def page_schedule():
    ms = [
        ["`M1`", "W1 Fri", "Assessment pack accepted", "DBA", "Azure SQL assessment rated, code report filed, recommendation re-run, baseline plan issued"],
        ["`M2`", "W2 Fri", "Landing zone ready", "Cloud", "Instance `Succeeded`, private, Entra only. Private storage. Provider registered. Upload test recorded"],
        ["`M3`", "W3 Wed", "Application ready", "App", "Pull request approved by a second reviewer, build green, deployed behind the waiting page, sign-in works"],
        ["`M4`", "W3 Fri", "Register ready for rehearsal", "DBA", "Blocking items confirmed with production evidence, or owned with a date before `M7`"],
        ["`M5`", "W4 Wed", "Timed rehearsals pass", "DBA", "Two rehearsals under 15 min freeze to validated. Rehearsal wave cancelled, not signed off"],
        ["`M6`", "W4 Thu", "Rollback dry run accepted", "Cloud", "Old site answers on SQL Server 2014, migrated databases and DMS tracking removed, time recorded"],
        ["`M7`", "W4 Fri", "Go/No-Go", "Lead", "Human sign-off recorded, re-run register attached"],
        ["`M8`", "W4 Sun", "Cutover", "DBA", "Freeze to validated under 15 min, writes opened after a clean pass B"],
        ["`M9`", "W5 Mon", "Validation signed off", "Lead", "Two-pass `RowCount` verdict `Passed`, wave signed off once"],
        ["`M10`", "W5 Fri", "Hypercare exit", "Lead", "Open items handed to Contoso operations, old server stopped and kept 30 days"],
    ]
    raci = [
        ["Discovery and assessments", "R", "C", "A/R", "C", "I"],
        ["Code assessment, plan, execution, review", "C", "A/R", "I", "C", "I"],
        ["Target and method decision", "R", "C", "C", "I", "A"],
        ["Landing zone and identities", "C", "C", "A/R", "R", "I"],
        ["Prerequisite register and evidence", "R", "R", "R", "R", "A"],
        ["Rehearsals and rollback dry run", "A/R", "R", "R", "I", "C"],
        ["Go/No-Go", "C", "C", "C", "C", "A/R"],
        ["Cutover and validation", "R", "R", "R", "I", "A"],
        ["Hypercare and handover", "R", "R", "R", "C", "A"],
    ]
    body = f"""
  {figure(diagram("migration-gantt.svg", "Gantt chart of the five week partner delivery schedule"), "Figure 4. Five weeks in four phases. The cutover is the Sunday that closes week 4. Durations are proposals for a 12 MB estate, confirmed at kickoff.")}
  {table(["ID", "When", "Milestone", "Owner", "Exit criteria"], ms, cls="tiny", widths=["9mm", "13mm", "34mm", "11mm", "109mm"])}
  {table(["RACI: R responsible, A accountable, C consulted, I informed", "Partner DBA", "Partner App Dev", "Partner Cloud/Net", "Security/IAM", "Contoso Lead"], raci, cls="tiny raci", widths=["62mm", "20mm", "20mm", "24mm", "22mm", "28mm"])}"""
    return page("Master schedule", "Five weeks, four phases, one Sunday", body)


def page_register_common():
    chips = (
        '<span class="cchip p-mute">Baseline plan: <b>0</b> confirmed, <b>20</b> unknown, <b>1</b> not applicable</span>'
        '<span class="cchip p-ok">Plan with evidence: <b>8</b> confirmed, <b>10</b> unknown, <b>3</b> not applicable, <b>0</b> missing</span>'
        '<span class="cchip p-info">Evidence: <b>20</b> records, 18 verified, 2 reported</span>'
    )
    body = f"""
  <p class="small">`generate-migration-prerequisite-plan` (knowledge base v1.11, path `P23`) lists 21 prerequisites. It ran twice on 5 December 2026. All evidence records come from the demo environment, so they prove the rehearsal and not production. Owners: DBA is Partner DBA, App is Partner App Dev, Cloud is Partner Cloud/Net, Sec is Security/IAM, Lead is the Contoso Migration Lead.</p>
  <div class="cchips">{chips}</div>
  <h3 class="cap" style="margin-top:0">Common prerequisites, COM-001 to COM-012</h3>
  {table(REG_HEAD, register_rows(COMMON), cls="tiny", widths=REG_W)}"""
    return page("Prerequisite register", "Twenty-one prerequisites stand between the partner and the Go", body)


def page_register_path():
    rules = [
        "No blocking prerequisite is `missing`.",
        "Every blocking `unknown` is closed with production evidence, or the migration lead accepts it in writing with a reason.",
        "The register is re-run with production evidence, and the output is attached to the decision.",
        "Two timed rehearsals under 15 minutes and one rollback dry run sit in the register.",
        "The signed change request counts the outage from the start of the migration (`P23-008`).",
    ]
    body = f"""
  <h3 class="cap" style="margin-top:0">Path prerequisites for P23, Azure DMS offline to Managed Instance</h3>
  {table(REG_HEAD, register_rows(PATH), cls="tiny", widths=REG_W)}
  {callout("important", "Go/No-Go is a human sign-off", "<p>The skill reports readiness, and a person says Go. The Contoso migration lead records the decision with the plan verdict beside it. The reference run recorded `go: human decision` in `05-freeze.json` with the verdict `unknown_requires_assessment` and 10 unknown items, because it was a demonstration. Production does not go that way.</p>")}
  <h3 class="cap">The migration lead signs a Go only when five conditions hold</h3>
  <ol class="ol">{"".join(f"<li>{m(r)}</li>" for r in rules)}</ol>"""
    return page("Prerequisite register and gate", "Path prerequisites and the Go/No-Go rule", body)


def page_catalyst():
    rows = [
        ["Appliance", "Install with the Physical scenario at the recommended 8 vCPU and 32 GB. The reference ran 4 vCPU and 16 GB and counts that as a risk. The installer turns off the Azure guest agent and blocks the metadata endpoint on purpose, so manage the appliance like an on-premises machine", "Appliance heartbeat in Catalyst"],
        ["Registration", "Generate the key in the portal, register through the appliance configuration manager. One device-code sign-in by a person is required. The reference run scripted this through calls internal to Azure Migrate, not a supported interface, so the partner uses the documented portal path unless Contoso accepts the scripts", "Appliance registered"],
        ["Guest discovery", "Add a Windows (non-domain) credential to the guest discovery list, then a SQL credential. Leave the guest discovery switch on Manual, as a physical appliance expects. Automatic belongs to VMware and Hyper-V, and on a physical appliance it raised error 952 on dependency analysis", "Software inventory, SQL Server with both databases, IIS sites"],
        ["Private Key Vault", "Catalyst creates a Key Vault that tenant policy turns private. Add a private endpoint from the appliance network", "Registration completes"],
        ["Assessments", "Run the Azure SQL assessment and the web app (IIS) assessment. Expect Managed Instance `Suitable` with a `TraceFlags` warning, SQL Database `ConditionallySuitable` (`CrossDatabaseReferences`, `ServiceBroker`), SQL Server on Azure VM `Suitable`. Re-run sizing on the 7-day baseline, because the first assessment is sized `AsOnPremises`", "Assessment rated, baseline filed"],
        ["Wave plan", "Generate the `PaaSPreferred` wave plan. The reference wave is `Wave1-WavePlan_contoso-orders-sql_PaaSPreferred`, `ReadyForExecution`", "Wave ready"],
    ]
    waves = [["1", "Go decision", "Approval"], ["2", "Freeze", "Manual"], ["3", "Backup", "Manual"], ["4", "Migrate the databases", "Catalyst, Azure DMS"], ["5", "Switch over", "Manual"], ["6", "Validate", "SQL skill"], ["7", "Close", "Approval"]]
    wave_html = "".join(f'<div class="st-cell"><div class="st-k">Step {a} · {esc(c)}</div><div class="st-v">{esc(b)}</div></div>' for a, b, c in waves)
    body = f"""
  {head("A", "Workstream A of 3 · Azure Catalyst", "Discovery and assessment", "Catalyst owns what runs in production: servers, SQL Server, databases, IIS and the waves. It does not read what the code does with its connection.", "catalyst", 1, 3)}
  {table(["Step", "What the partner does", "Exit evidence"], rows, cls="keyfirst", widths=["24mm", "116mm", "36mm"])}
  <h3 class="cap">The wave, seven steps</h3>
  <div class="strip" style="grid-template-columns: repeat(7, 1fr)">{wave_html}</div>
  {callout("warning", "Never sign off a rehearsal wave", "<p>A completed Catalyst wave run locks for good. In a rehearsal, stop before the final approval, cancel the run (wave, Execution runs, Cancel) and reset the estate. Only the production run signs off.</p>")}"""
    return page_raw(body)


def page_modernize():
    rows = [
        ["Assess", "`modernize assess --source . --format markdown --no-tty`", "5 findings, 0 mandatory blockers, effort Medium. `System.Data.SqlClient` 31, SQL connection 1, local OS access 1, connection strings without configuration builders 1, static content 1"],
        ["Plan", "`modernize plan create` with a prompt built from the Step 3 recommendation, `--plan-name to-azure --language dotnet --assess-file-path` the aggregate report", "Targets Managed Instance. Without the recommendation, Modernize CLI defaults to Azure SQL Database, the target the rules rule out"],
        ["Baseline", "Task `000-setup-baseline` freezes 19 test cases", "The reference run stopped here: no unit test project exists, so `passUnitTests` stays false. Add a test project or accept the frozen cases in writing"],
        ["Execute", "`modernize plan execute --plan-name to-azure` on branch `modernize/to-azure-<date>`", "`Microsoft.Data.SqlClient` 6.0.2 and `Azure.Identity` replace `System.Data.SqlClient`. SQL login and password leave `Web.config`. Connection string uses `Authentication=Active Directory Managed Identity`"],
        ["CVEs", "Task `003-security-cve-remediation`", "`System.Security.Cryptography.Pkcs` 8.0.1 moves to 8.0.2, clearing 2 CVEs. The reference run scanned 41 packages and left 0"],
        ["Easy Auth", "One line in `Global.cs`", "Entra Easy Auth gives `NameIdentifier` but not the legacy ACS claim, so `@Html.AntiForgeryToken()` throws on the home page without it"],
        ["Review", "Pull request `modernize/to-azure` into `main`", "Reference pull request #3: 15 files, 524 lines added, 70 removed. A second reviewer approves it, because GitHub does not let an author approve their own pull request"],
        ["Deploy", "Kudu zip deploy with a Microsoft Entra token, no publishing password", "The site stays behind the waiting page until the cutover. Easy Auth guards every page except `/Health`"],
    ]
    rows[-1][2] = rows[-1][2].replace("`/Health`", "`/Home/Health`")
    diff = diff_block([
        " protected void Application_Start()",
        " {",
        "+    // App Service Entra Easy Auth provides NameIdentifier without the legacy ACS identityprovider claim.",
        "+    AntiForgeryConfig.UniqueClaimTypeIdentifier = ClaimTypes.NameIdentifier;",
        "+",
        "     ViewEngines.Engines.Clear();",
    ])
    body = f"""
  {head("B", "Workstream B of 3 · Modernize CLI", "Code and application", "Modernize CLI reads the code, never the servers or anything inside SQL Server. It works in an isolated git worktree of the tag `legacy-2014`, never on `main`, through `scripts/modernize.ps1`.", "modernize", 2, 3)}
  <p class="small">The launcher clears the `COPILOT_*` variables that cause an SDK protocol mismatch and installs .NET AppCAT from an internal NuGet feed when nuget.org is blocked. The build workstation needs the Visual Studio Build Tools with the web build tools and the .NET Framework 4.7.2 targeting pack.</p>
  {table(["Step", "Action", "Result and gate"], rows, cls="keyfirst dense", widths=["18mm", "62mm", "96mm"])}
  {diff}
  {callout("note", "Two defaults the partner overrides", "<p>The Modernize CLI dashboard recommends Azure SQL Database and an upgrade to .NET 10. The first is wrong for this workload, and Contoso declined the second for this wave. A first managed identity sign-in also needs binding redirects for `Azure.Core` and `Azure.Identity` on .NET Framework, or it throws a `FileLoadException`. The redirects ship in the pull request.</p>")}"""
    return page_raw(body)


def page_dms():
    steps = [
        ["0. Go confirmed", "The Contoso migration lead confirms the Go and records it with the plan verdict", "Recorded before the freeze", "Before T+0"],
        ["1. Freeze", "Maintenance page on the old IIS site, background activity stopped, no user session on the databases", "0 open sessions", "T+0"],
        ["2. Backups", "Full backup of each database `WITH CHECKSUM`, then `RESTORE VERIFYONLY`. One file per database, each in its own folder", "`RESTORE HEADERONLY`: one set per file", "T+2 min 34 s with upload"],
        ["3. Private upload", "Entra token over the private endpoint. Public access is disabled and shared keys are off, so no key or SAS token exists", "Folders readable by the instance", "Inside step 2"],
        ["4. Azure DMS offline", "ARM `Microsoft.DataMigration/databaseMigrations`, API `2025-06-30`, `authType: ManagedIdentity`. The instance reads each folder with its system-assigned identity", "Both databases `Online`", "T+5 min 34 s, restore 3 min 00 s"],
        ["5. Roles, switch-over", "Website identity gets read, write, execute on `ContosoOrders` and read on `ContosoArchive`. Set the connection string. Keep the waiting page up", "Health page answers", "T+8 min 47 s"],
        ["6. Validate", "`validate-post-migration-data`, `RowCount`, quiesced. Pass A and pass B on source and target", "Verdict `Passed`", "T+12 min 45 s, one pass"],
        ["7. Open", "Remove the waiting page and record the time", "Health page shows Azure SQL Managed Instance", "Target under 15 min"],
    ]
    arm = code_block('''{
  "properties": {
    "kind": "SqlMi",
    "sourceDatabaseName": "ContosoOrders",
    "offlineConfiguration": { "offline": true, "lastBackupName": "<backup file>" },
    "backupConfiguration": { "sourceLocation": { "fileStorageType": "AzureBlob", "azureBlob": {
      "authType": "ManagedIdentity",
      "identity": { "type": "SystemAssigned" },
      "blobContainerName": "backups/ContosoOrders",
      "storageAccountResourceId": "<storage account resource id>" } } }
  }
}''')
    body = f"""
  {head("C", "Workstream C of 3 · Azure DMS and SQL skills", "Cutover and validation runbook", "T+0 is the freeze. The benchmark column comes from the reference run of 5 December 2026.", "skills", 3, 3)}
  {table(["Step", "What happens", "Gate", "Benchmark"], steps, cls="dense", widths=["25mm", "78mm", "36mm", "37mm"])}
  <div class="two"><div>{arm}</div><div>{callout("note", "Why the portal wizard fails", "<p>The wizard runs in a browser outside the VNet. With `publicNetworkAccess: Disabled` and `allowSharedKeyAccess: false`, that browser cannot list containers. The ARM call with a managed identity needs no SAS token, no storage key and no self-hosted integration runtime.</p>")}</div></div>
  {callout("important", "Validate before you open", "<p>In the reference run the website went live at T+8 min 47 s and the single validation snapshot came 3 min 58 s later. All 23,814 rows in 5 tables matched with 0 difference, yet `validate-post-migration-data` reported the wave as not signed off: the target had accepted writes, and one capture cannot show that it stayed unchanged. The partner reverses the order. With the waiting page up the target takes no writes, so pass A and pass B on source and target prove stability. Opening write traffic waits for a clean pass B.</p>")}"""
    return page_raw(body)


def page_raw(body):
    return f'<section class="page">{body}</section>'


def page_risks():
    adr = [
        ["0001", "All resources in Sweden Central", "Confirm Managed Instance and DMS availability on the production subscription"],
        ["0002", "Smallest VMs: server 2 vCPU and 4 GB, appliance 4 vCPU and 16 GB", "Reference sizes. Size the appliance at 8 vCPU and 32 GB"],
        ["0003", "Private network: no public IP, inbound Internet denied, Bastion Developer, Managed Instance Entra only, storage private endpoint", "Keep the same private design in production"],
        ["0004", "Managed Instance on the free offer: 4 vCores, 64 GB, 720 vCore-hours a month for 12 months", "A reference cost lever, not a production size. The baseline sets the tier"],
        ["0005", "Modernize CLI runs on a workstation, no developer VM", "Provide a build workstation, use `scripts/modernize.ps1`"],
        ["0006", "Follow the tenant governance, never bypass it", "No opt-out tags. Storage and Key Vault stay private. No secret in any file"],
        ["0007", "The appliance runs without the Azure guest agent", "Run Command and extensions do not work on it. Manage it through the console"],
        ["0008", "Website code in `app/ContosoOrders` and in the customer repository `contoso-orders`, tag `legacy-2014`", "Modernize CLI works in a worktree of the tag, never on `main`"],
        ["0009", "Catalyst project and appliance registration by script", "Not a supported interface. The portal path stays the fallback"],
    ]
    risks = [
        ["Tenant governance deletes the Bastion RDP rule for 168.63.129.16", "No console access to the VMs", "Re-apply the rule (the reference `Start` phase does it), check before each rehearsal, script through Run Command", "Cloud"],
        ["Key Vault and storage turn private by policy", "Portal DMS wizard cannot list containers. Appliance registration could fail on the private vault", "DMS through ARM with a managed identity, Entra tokens for uploads, private endpoint to the vault. Never use the opt-out tag", "Cloud, Sec"],
        ["Appliance below the recommended size", "Slow or failing discovery", "Size it at 8 vCPU and 32 GB from day 1", "Cloud"],
        ["DMS offline runs through the API, preview features accepted", "Behaviour tied to API `2025-06-30`, no portal fallback", "Pin the version, keep the request body under change control, rehearse twice", "DBA"],
        ["Managed Instance provisioning", "First instance in a subnet took 1 h 58 min for the virtual cluster. Creation is denied unless Entra-only. The service manages the subnet NSG and route table", "Start on day 1 of week 2, create Entra-only, never redeploy the subnet rules", "Cloud"],
        ["Easy Auth claim, binding redirects", "HTTP 500 on the home page, or `FileLoadException` on `Azure.Core`", "`Global.cs` line and redirects in the pull request. Integration test on App Service. Kudu: `LogFiles/eventlog.xml`", "App"],
        ["Upload path untested, window unrehearsed", "Largest risk of the recommendation: cutover passes its window", "Upload test in week 2, timed rehearsals in week 4, fallback to SQL Server on Azure VM", "DBA"],
        ["17 logins of unknown type, `TraceFlags` warning", "DMS may skip Windows logins. An unsupported flag could block the target", "Inventory by type and list the flags in weeks 1 and 2", "DBA"],
        ["SQL Server 2014 ESU unknown", "If the cutover slips, ESU needs Azure Arc and runs to 13 July 2027", "Contoso confirms the status in week 1 and holds the date", "Lead"],
    ]
    body = f"""
  <h3 class="cap" style="margin-top:0">Architecture decisions, ADR 0001 to 0009</h3>
  {table(["ADR", "Decision", "What it means for the partner"], adr, cls="tiny", widths=["10mm", "92mm", "74mm"])}
  <h3 class="cap">Risk register</h3>
  {table(["Risk", "Impact", "Mitigation", "Owner"], risks, cls="tiny", widths=["38mm", "46mm", "74mm", "18mm"])}"""
    return page("Decisions and risks", "Nine decisions, nine risks, one owner each", body)


def page_rollback():
    cards = (
        '<div class="card" style="--tc:#a4262c"><h4>Trigger</h4><div class="steps">30 minutes into the window</div><dl><dt>Rule</dt><dd>Restore or validation not green at 30 minutes means roll back. That leaves 30 minutes of the 1 hour RTO to bring the old site back.</dd></dl></div>'
        '<div class="card" style="--tc:#0f6cbd"><h4>Action</h4><div class="steps">`demo.ps1 -Phase Reset`</div><dl><dt>Reference implementation</dt><dd>About 2 minutes on the reference estate. Old site online with its SQL login, new site back on its waiting page, migrated databases and DMS tracking deleted, evidence in `07-rollback.json`.</dd></dl></div>'
        '<div class="card" style="--tc:#107c10"><h4>Retention</h4><div class="steps">30 days</div><dl><dt>After a successful cutover</dt><dd>The old server stays stopped, not deleted, for 30 days. The rollback was rehearsed on 4 December and the old website answered again.</dd></dl></div>'
    )
    sign = [
        ["Landing zone and private networking (`M2`)", "Partner Cloud/Net", "", ""],
        ["Assessment pack, recommendation, prerequisite register (`M1`, `M4`)", "Partner DBA", "", ""],
        ["Application pull request and deployment (`M3`)", "Partner App Dev", "", ""],
        ["Identities, roles and policy evidence (`COM-004`, `P23-003`)", "Security/IAM", "", ""],
        ["Rehearsals and rollback dry run (`M5`, `M6`)", "Partner DBA", "", ""],
        ["Go/No-Go decision (`M7`)", "Contoso Migration Lead", "", ""],
        ["Cutover and validation sign-off (`M8`, `M9`)", "Contoso Migration Lead", "", ""],
        ["Hypercare exit and handover (`M10`)", "Contoso Migration Lead", "", ""],
    ]
    body = f"""
  <p>Before the website switches to Azure, the old server stays untouched and frozen. The last reversible point is the moment write traffic opens on Azure. Before it, the source holds every order. After it, a rollback would discard orders written on the Managed Instance, which is why validation comes first.</p>
  <div class="cards3">{cards}</div>
  {callout("success", "What a rollback restores", "<p>The old website returns online with its SQL login on SQL Server 2014, which cannot use managed identity. The new website returns to its waiting page. Migrated databases and DMS tracking resources are deleted from the Managed Instance. The partner adapts the reference script into a production rollback and rehearses it in week 4.</p>")}
  <h3 class="cap">Partner handover sign-off</h3>
  {table(["Deliverable", "Accepted by", "Name", "Date"], sign, cls="sig", widths=["80mm", "40mm", "34mm", "22mm"])}
  <div class="docfoot">Evidence for every fact lives in `artifacts/`: the recommendation, both prerequisite plans, the evidence register, the code insights and the modernization plan, plus `docs/08-cutover-runbook.md`. Regenerate this PDF with `python cockpit/tools/build-plan-pdf.py`.</div>"""
    return page("Rollback and handover", "How the partner goes back, and who signs what", body)


BUILDERS = [page_mandate, page_baseline, page_architecture, page_decision, page_unknowns, page_schedule, page_register_common, page_register_path, page_catalyst, page_modernize, page_dms, page_risks, page_rollback]


def build_html():
    pages = [page_cover()] + [b() for b in BUILDERS]
    body = "".join(markup(p) for p in pages)
    return f'<!DOCTYPE html><html lang="en"><head><meta charset="utf-8"><title>{esc(TITLE)}</title><style>{CSS}</style></head><body>{body}</body></html>', len(pages)


# ----------------------------------------------------------------------------------------------
# Lint and layout checks
# ----------------------------------------------------------------------------------------------
def lint(html_str):
    text = re.sub(r"<style.*?</style>", " ", html_str, flags=re.S)
    text = re.sub(r"<svg.*?</svg>", " ", text, flags=re.S)
    text = re.sub(r"<[^>]+>", " ", text)
    problems = []
    for ch, name in (("\u2014", "em dash"), ("\u2013", "en dash")):
        if ch in text:
            problems.append(f"{name} in the page text")
    for word in BANNED:
        if re.search(rf"\b{word}", text, re.I):
            problems.append(f"banned word: {word}")
    for rel in (OUT_MD, MEDIA / "migration-gantt.svg"):
        if rel.exists():
            src = rel.read_text(encoding="utf-8")
            if "\u2014" in src or "\u2013" in src:
                problems.append(f"dash in {rel.name}")
            for word in BANNED:
                if re.search(rf"\b{word}", src, re.I):
                    problems.append(f"banned word {word} in {rel.name}")
    return problems


def horizontal_overflow(browser, html_str):
    pg = browser.new_page(viewport={"width": 665, "height": 960})
    pg.emulate_media(media="print")
    pg.set_content(html_str, wait_until="load")
    found = pg.evaluate(
        """() => [...document.querySelectorAll('.page *')]
            .filter((e) => e.getBoundingClientRect().right > 666 && !(e instanceof SVGElement))
            .map((e) => e.tagName.toLowerCase() + '.' + (e.className || '') + ' ' + (e.textContent || '').trim().slice(0, 40))
            .slice(0, 8)"""
    )
    pg.close()
    return found


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--check", action="store_true", help="run every check and render in memory, write no PDF")
    ap.add_argument("--preview", help="folder for one PNG per page (needs PyMuPDF)")
    args = ap.parse_args()

    checked, problems = check_sources()
    print(f"source check: {checked} facts compared with artifacts/, {len(problems)} differences")
    for p in problems:
        print(f"  DIFFERENCE {p}")
    if problems:
        sys.exit("The plan no longer matches the artifacts: update the embedded facts in build-plan-pdf.py.")

    html_str, expected = build_html()
    bad = lint(html_str)
    print(f"lint: {len(bad)} problems")
    for b in bad:
        print(f"  LINT {b}")
    if bad:
        sys.exit("Fix the text before rendering.")

    with sync_playwright() as p:
        browser = p.chromium.launch(channel="msedge", headless=True)
        wide = horizontal_overflow(browser, html_str)
        if wide:
            browser.close()
            sys.exit("Content wider than the page column:\n  " + "\n  ".join(wide))
        page = browser.new_page()
        page.set_content(html_str, wait_until="load")
        page.evaluate("document.fonts.ready")
        data = page.pdf(prefer_css_page_size=True, print_background=True, tagged=True, outline=True)
        browser.close()

    import fitz  # PyMuPDF

    doc = fitz.open(stream=data, filetype="pdf")
    pages = len(doc)
    print(f"render: {pages} pages for {expected} sections")
    if pages != expected:
        for i, pg in enumerate(doc, start=1):
            lines = [ln for ln in pg.get_text().strip().splitlines() if not ln.startswith(("CONTOSO ORDERS", "PARTNER MIGRATION", "Page ", "Azure Catalyst"))]
            print(f"  page {i}: {lines[:2]} ... {lines[-1:]}")
        sys.exit("A section overflowed onto an extra page. Shorten it or split it. No PDF written.")
    low = []
    for i, pg in enumerate(doc, start=1):
        if i == 1:
            continue
        bottoms = [b[3] for b in pg.get_text("blocks") if b[3] < pg.rect.height - 60]
        fill = (max(bottoms) - 65) / (pg.rect.height - 125) if bottoms else 0
        if fill < .5:
            low.append(f"page {i} {fill:.0%}")
    print("page fill below 50%: " + (", ".join(low) if low else "none"))
    if args.check:
        print("check only: no PDF written")
        return
    OUT_PDF.parent.mkdir(parents=True, exist_ok=True)
    OUT_PDF.write_bytes(data)
    print(f"PDF written: {OUT_PDF} ({OUT_PDF.stat().st_size / 1024:.0f} KB, {pages} pages)")
    if args.preview:
        out = pathlib.Path(args.preview)
        out.mkdir(parents=True, exist_ok=True)
        for i, pg in enumerate(doc, start=1):
            pg.get_pixmap(dpi=110).save(out / f"p{i:02d}.png")


if __name__ == "__main__":
    main()
