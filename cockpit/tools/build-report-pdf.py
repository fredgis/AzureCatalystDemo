"""Builds the printable migration report (docs/report/migration-report.pdf).

A4, 14 pages: editorial cover, executive summary, the full six-step story of the live cutover of
5 December 2026 (discovery and assessment: 4 December), the Before / During / After diagrams, the
validation result and the evidence index. The page is plain HTML and CSS rendered by Microsoft Edge
through Playwright, with the vector diagrams of docs/media embedded at their native aspect ratio.

    python cockpit/tools/build-report-pdf.py
    python cockpit/tools/build-report-pdf.py --preview <folder>    (also writes one PNG per page, needs PyMuPDF)

The numbers of the run are an embedded snapshot (the artifacts of steps 5 and 6 move to
artifacts/runs/ when the demo is reset). check_snapshot() compares the snapshot with the artifacts
that are still present (05-*.json, 06-validation-script.json, the prerequisite plans, the evidence
register and the Live CLI run times), so a report never drifts from the run it describes.
"""
import argparse
import base64
import datetime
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
OUT_PDF = ROOT / "docs" / "report" / "migration-report.pdf"

TITLE = "Contoso Orders: from SQL Server 2014 to Azure"
TOOL = {"catalyst": "#0f6cbd", "modernize": "#24292f", "skills": "#037579"}
STEP_TOOL = {1: "catalyst", 2: "modernize", 3: "skills", 4: "modernize", 5: "catalyst", 6: "skills"}
STEP_NAMES = {1: "Discover", 2: "Read the code", 3: "Decide", 4: "Adapt the code", 5: "Migrate", 6: "Check"}
TOOL_NAMES = {"catalyst": "Azure Catalyst", "modernize": "Modernize CLI", "skills": "SQL skills"}

URL_CATALYST = "https://learn.microsoft.com/en-us/azure/migrate/migrate-services-overview?view=migrate"
URL_MODERNIZE = "https://learn.microsoft.com/en-us/azure/developer/github-copilot-app-modernization/overview"
URL_SKILLS = "https://github.com/microsoft/microsoft-sql/tree/main/plugins/microsoft-sql-migration"

# Snapshot of the live run (UTC). check_snapshot() verifies it against artifacts/ when they are present.
RUN = {
    "frozenAt": "2026-12-05T13:46:33Z",
    "backupAt": "2026-12-05T13:49:07Z",
    "dbCreatedAt": "2026-12-05T13:50:28Z",
    "restoredAt": "2026-12-05T13:52:07Z",
    "cutoverAt": "2026-12-05T13:55:20Z",
    "snapshotAt": "2026-12-05T13:59:18Z",
    "miVersion": "12.0.2000.8",
    # Seconds between artifact timestamps: freeze to backup, backup to restore, freeze to cutover, freeze to snapshot.
    "seconds": {"backup": 154, "restore": 180, "window": 527, "validated": 765},
    "backups": {
        "ContosoOrders": {"bytes": 3465216, "rows": 15814, "tables": 4, "lastLsn": "73000000030400001", "sha": "1ed809bbd076"},
        "ContosoArchive": {"bytes": 3203072, "rows": 8000, "tables": 1, "lastLsn": "45000000012800001", "sha": "fa6dca0f2b74"},
    },
    "rows": {  # table: (frozen source, SQL Managed Instance)
        "ContosoOrders.dbo.Customers": (200, 200),
        "ContosoOrders.dbo.Products": (40, 40),
        "ContosoOrders.dbo.Orders": (5287, 5287),
        "ContosoOrders.dbo.OrderLines": (10287, 10287),
        "ContosoArchive.dbo.ArchivedOrders": (8000, 8000),
    },
    "baseline": {"confirmed": 0, "not_applicable": 1, "missing": 0, "unknown": 20},
    "withEvidence": {"confirmed": 8, "not_applicable": 3, "missing": 0, "unknown": 10},
    "evidence": {"verified": 18, "reported": 2},
    # Wall-clock seconds of the Live CLI runs (.state/cli-runs, local only).
    "cli": {"assess": 39, "recommend": 435, "prerequisites": 467, "plan": 73, "execute": 315, "evidence": 495, "validate": 307},
}


# ----------------------------------------------------------------------------------------------
# Snapshot check
# ----------------------------------------------------------------------------------------------
def _json(rel):
    p = ARTIFACTS / rel
    return json.loads(p.read_text(encoding="utf-8-sig")) if p.exists() else None


def _secs(start, end):
    parse = lambda s: datetime.datetime.fromisoformat(s.replace("Z", "+00:00"))
    return round((parse(end) - parse(start)).total_seconds())


def check_snapshot():
    """Returns (checked, problems, skipped) comparing RUN with the artifacts still on disk."""
    checked, problems, skipped = 0, [], []

    def eq(label, got, want):
        nonlocal checked
        checked += 1
        if got != want:
            problems.append(f"{label}: artifact has {got!r}, report says {want!r}")

    freeze, backup, restore = _json("05-freeze.json"), _json("05-backup.json"), _json("05-restore.json")
    cutover, valid = _json("05-cutover.json"), _json("06-validation-script.json")
    if freeze and backup and restore and cutover and valid:
        eq("freeze", freeze["frozenAt"], RUN["frozenAt"])
        eq("freeze sessions", freeze["userSessionsOnDbs"], 0)
        eq("freeze go verdict", freeze["go"]["verdict"], "unknown_requires_assessment")
        eq("backup time", backup["takenAt"], RUN["backupAt"])
        for db in backup["databases"]:
            want = RUN["backups"][db["name"]]
            eq(f"{db['name']} bytes", db["bytes"], want["bytes"])
            eq(f"{db['name']} rows", db["userTableRows"], want["rows"])
            eq(f"{db['name']} tables", db["userTables"], want["tables"])
            eq(f"{db['name']} LSN", db["lastLsn"], want["lastLsn"])
            eq(f"{db['name']} sha256", db["sha256"][:12], want["sha"])
        eq("restore time", restore["restoredAt"], RUN["restoredAt"])
        eq("DMS service", restore["dmsService"], "ContosoDMSDemo")
        eq("cutover", cutover["cutoverAt"], RUN["cutoverAt"])
        eq("SQL MI version", cutover["websiteHealth"]["dbVersion"], RUN["miVersion"])
        eq("snapshot time", valid["checkedAt"], RUN["snapshotAt"])
        eq("validation result", valid["result"], "Passed")
        eq("DMS database creation", valid["comparison"]["migratedAt"], RUN["dbCreatedAt"])
        eq("seconds, freeze to backup", _secs(freeze["frozenAt"], backup["takenAt"]), RUN["seconds"]["backup"])
        eq("seconds, backup to restore", _secs(backup["takenAt"], restore["restoredAt"]), RUN["seconds"]["restore"])
        eq("seconds, freeze to cutover", _secs(freeze["frozenAt"], cutover["cutoverAt"]), RUN["seconds"]["window"])
        eq("seconds, freeze to snapshot", _secs(freeze["frozenAt"], valid["checkedAt"]), RUN["seconds"]["validated"])
        seen = {}
        for db in valid["databases"]:
            for t in db["tables"]:
                seen[f"{db['database']}.{t['table']}"] = (t["source"], t["target"])
        eq("validation tables", seen, RUN["rows"])
        eq("validation total", sum(v[0] for v in seen.values()), sum(v[1] for v in seen.values()))
    else:
        skipped.append("steps 5 and 6 (artifacts moved to artifacts/runs/ by Reset)")

    evidence = _json("03-evidence/evidence.json")
    if evidence:
        counts = {}
        for rec in evidence:
            counts[rec["status"]] = counts.get(rec["status"], 0) + 1
        for status, want in RUN["evidence"].items():
            eq(f"evidence {status}", counts.get(status, 0), want)
    else:
        skipped.append("03-evidence/evidence.json")

    for name, key in (("03-prerequisite-plan.json", "baseline"), ("03-prerequisite-plan-with-evidence.json", "withEvidence")):
        plan = _json(name)
        if plan:
            counts = {}
            for item in plan["prerequisites"]:
                counts[item["status"]] = counts.get(item["status"], 0) + 1
            for status, want in RUN[key].items():
                eq(f"{key} {status}", counts.get(status, 0), want)
        else:
            skipped.append(name)

    runs_dir = ROOT / ".state" / "cli-runs"
    ids = {"assess": "assess", "recommend": "recommend", "prerequisites": "prerequisites", "plan": "plan", "execute": "execute", "evidence": "prerequisites-evidence", "validate": "validate"}
    if runs_dir.exists():
        for key, name in ids.items():
            rec = runs_dir / f"{name}.json"
            if rec.exists():
                eq(f"Live CLI run {key}", round(json.loads(rec.read_text(encoding="utf-8-sig"))["durationMs"] / 1000), RUN["cli"][key])
    else:
        skipped.append("Live CLI run times (.state/cli-runs is local only)")
    return checked, problems, skipped


def prereq_statuses(name):
    plan = _json(name)
    if not plan:
        sys.exit(f"artifacts/{name} is missing: the report draws its prerequisite grid from it")
    return {p["id"]: p["status"] for p in plan["prerequisites"]}


# ----------------------------------------------------------------------------------------------
# Small HTML helpers
# ----------------------------------------------------------------------------------------------
def esc(s):
    return html.escape(str(s), quote=True)


_RAW_SPAN = re.compile(r'(<span class="(?:pill|small)[^"]*">.*?</span>)')
_TAG = re.compile(r"(<[^>]+>)")


def _inline(s):
    s = re.sub(r"`([^`]+)`", r"<code>\1</code>", s)
    return re.sub(r"\*\*([^*]+)\*\*", r"<strong>\1</strong>", s)


def m(s):
    """Mini markup for plain text: escapes it, then turns `code` and **bold** into tags. Pill and small spans pass through."""
    out = []
    for part in _RAW_SPAN.split(str(s)):
        out.append(part if part.startswith('<span class="') else _inline(esc(part)))
    return "".join(out)


def markup(page_html):
    """Final pass over a page: `code` and **bold** inside the text between tags (never inside <pre>)."""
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


def diagram(name, alt, cls="diagram"):
    return f'<img class="{cls}" alt="{esc(alt)}" src="{b64(MEDIA / name, "image/svg+xml")}">'


def pill(text, tone="mute"):
    return f'<span class="pill p-{tone}">{esc(text)}</span>'


def small(text):
    return f'<span class="small">{text}</span>'


def table(headers, rows, aligns=None, cls=""):
    aligns = aligns or [""] * len(headers)
    head = "".join(f'<th class="{a}">{m(h)}</th>' for h, a in zip(headers, aligns))
    body = ""
    for row in rows:
        row_cls = ""
        if isinstance(row, dict):
            row_cls, row = row["cls"], row["cells"]
        body += f'<tr class="{row_cls}">' + "".join(f'<td class="{a}">{m(c)}</td>' for c, a in zip(row, aligns)) + "</tr>"
    return f'<table class="tbl {cls}"><thead><tr>{head}</tr></thead><tbody>{body}</tbody></table>'


def callout(kind, title, body_html):
    return f'<div class="callout c-{kind}"><div class="c-title">{esc(title)}</div><div class="c-body">{body_html}</div></div>'


def code_block(text, cls=""):
    return f'<pre class="code {cls}"><code>{esc(text)}</code></pre>'


def diff_block(lines, cls=""):
    out = []
    for line in lines:
        kind = "add" if line.startswith("+") else "del" if line.startswith("-") else "ctx"
        out.append(f'<span class="d-{kind}">{esc(line) or "&nbsp;"}</span>')
    return f'<pre class="code diff {cls}"><code>{"".join(out)}</code></pre>'


def figure(img_html, caption):
    return f'<figure class="fig">{img_html}<figcaption>{m(caption)}</figcaption></figure>'


def kpi(value, label, tone):
    return f'<div class="kpi k-{tone}"><div class="k-val">{esc(value)}</div><div class="k-lbl">{m(label)}</div></div>'


def progress(step, tool_now=None):
    dots = ""
    for n in range(1, 7):
        tool = (tool_now if n == step and tool_now else STEP_TOOL[n])
        state = "now" if n == step else "done"
        dots += f'<span class="pd pd-{state} t-{tool}" title="Step {n}: {esc(STEP_NAMES[n])}">{n}</span>'
    return f'<div class="progress" aria-label="Step {step} of 6">{dots}</div>'


def step_head(n, title, lead, tool=None):
    tool = tool or STEP_TOOL[n]
    return (
        f'<header class="step-head t-{tool}"><div class="sh-num">{n}</div>'
        f'<div class="sh-txt"><div class="sh-eyebrow">Step {n} of 6 &nbsp;·&nbsp; {esc(TOOL_NAMES[tool])}</div>'
        f'<h2>{esc(title)}</h2></div>{progress(n, tool)}</header>' + (f'<p class="sh-lead">{m(lead)}</p>' if lead else "")
    )


def strip(items):
    cells = "".join(f'<div class="st-cell"><div class="st-k">{esc(k)}</div><div class="st-v">{m(v)}</div></div>' for k, v in items)
    return f'<div class="strip">{cells}</div>'


def tiles(statuses):
    names = {"confirmed": "Confirmed", "not_applicable": "Not applicable", "unknown": "Unknown", "missing": "Missing"}
    out = "".join(f'<div class="tile s-{st}" title="{esc(names[st])}">{esc(pid)}</div>' for pid, st in statuses.items())
    return f'<div class="tiles">{out}</div>'


def count_chips(counts):
    labels = [("confirmed", "Confirmed"), ("not_applicable", "Not applicable"), ("missing", "Missing"), ("unknown", "Unknown")]
    return "".join(f'<span class="cchip s-{k}"><b>{counts.get(k, 0)}</b> {lbl}</span>' for k, lbl in labels)


# ----------------------------------------------------------------------------------------------
# Cover hero (vector, drawn here)
# ----------------------------------------------------------------------------------------------
def smooth_path(pts):
    d = f"M{pts[0][0]:.2f},{pts[0][1]:.2f}"
    for i in range(len(pts) - 1):
        p0 = pts[i - 1] if i > 0 else pts[i]
        p1, p2 = pts[i], pts[i + 1]
        p3 = pts[i + 2] if i + 2 < len(pts) else p2
        c1 = (p1[0] + (p2[0] - p0[0]) / 6, p1[1] + (p2[1] - p0[1]) / 6)
        c2 = (p2[0] - (p3[0] - p1[0]) / 6, p2[1] - (p3[1] - p1[1]) / 6)
        d += f" C{c1[0]:.2f},{c1[1]:.2f} {c2[0]:.2f},{c2[1]:.2f} {p2[0]:.2f},{p2[1]:.2f}"
    return d


def path_points(pts, per_segment=14):
    """Points along the same Catmull-Rom curve as smooth_path, for the particle stream."""
    out = []
    for i in range(len(pts) - 1):
        p0 = pts[i - 1] if i > 0 else pts[i]
        p1, p2 = pts[i], pts[i + 1]
        p3 = pts[i + 2] if i + 2 < len(pts) else p2
        c1 = (p1[0] + (p2[0] - p0[0]) / 6, p1[1] + (p2[1] - p0[1]) / 6)
        c2 = (p2[0] - (p3[0] - p1[0]) / 6, p2[1] - (p3[1] - p1[1]) / 6)
        for k in range(per_segment):
            t = k / per_segment
            u = 1 - t
            x = u**3 * p1[0] + 3 * u * u * t * c1[0] + 3 * u * t * t * c2[0] + t**3 * p2[0]
            y = u**3 * p1[1] + 3 * u * u * t * c1[1] + 3 * u * t * t * c2[1] + t**3 * p2[1]
            out.append((x, y))
    return out


def particles(pts):
    rnd = random.Random(7)
    dots = []
    for x, y in path_points(pts):
        for _ in range(2):
            dx, dy = rnd.uniform(-1.2, 1.2), rnd.uniform(-9, 9)
            r = rnd.choice((.25, .35, .5, .7, .9))
            o = rnd.uniform(.18, .75)
            dots.append(f'<circle cx="{x + dx:.2f}" cy="{y + dy:.2f}" r="{r}" fill="#ffffff" fill-opacity="{o:.2f}"/>')
    return "".join(dots)


def hero_svg():
    w, h = 176, 150
    nodes = [(24, 126), (51, 116), (78, 122), (105, 108), (132, 112), (158, 97)]
    rings = "".join(f'<circle cx="150" cy="26" r="{r}" fill="none" stroke="#ffffff" stroke-opacity="{o}" stroke-width=".28"/>' for r, o in ((16, .22), (30, .17), (44, .13), (58, .10), (72, .08), (86, .06), (100, .05)))
    tiles_svg = ""
    pattern = [[1, 0, 1, 1], [0, 1, 1, 0], [1, 1, 0, 1]]
    for r, row in enumerate(pattern):
        for c, on in enumerate(row):
            x, y = 123 + c * 12, 12 + r * 12
            fill = f'fill="#ffffff" fill-opacity="{.20 if on else .06}"'
            tiles_svg += f'<rect x="{x}" y="{y}" width="9" height="9" rx="2.2" {fill} stroke="#ffffff" stroke-opacity=".28" stroke-width=".25"/>'
    grid = "".join(f'<line x1="0" y1="{y}" x2="{w}" y2="{y}" stroke="#ffffff" stroke-opacity=".07" stroke-width=".2"/>' for y in range(84, 150, 6))
    grid += "".join(f'<line x1="{x}" y1="84" x2="{x}" y2="{h}" stroke="#ffffff" stroke-opacity=".07" stroke-width=".2"/>' for x in range(0, w + 1, 12))
    path = smooth_path(nodes)
    node_svg = ""
    for i, (x, y) in enumerate(nodes, start=1):
        tool = STEP_TOOL[i]
        node_svg += (
            f'<circle cx="{x}" cy="{y}" r="7.4" fill="#ffffff" fill-opacity=".16"/>'
            f'<circle cx="{x}" cy="{y}" r="5.3" fill="#ffffff"/>'
            f'<text x="{x}" y="{y + 2.15}" text-anchor="middle" font-family="Segoe UI Variable Display, Segoe UI, sans-serif" font-weight="700" font-size="6.4" fill="{TOOL[tool]}">{i}</text>'
            f'<text x="{x}" y="{y + 13.2}" text-anchor="middle" font-family="Segoe UI Variable Text, Segoe UI, sans-serif" font-weight="600" font-size="3.5" fill="#ffffff">{esc(STEP_NAMES[i])}</text>'
            f'<text x="{x}" y="{y + 17.4}" text-anchor="middle" font-family="Segoe UI Variable Text, Segoe UI, sans-serif" font-size="2.9" fill="#cfe6fb">{esc(TOOL_NAMES[tool])}</text>'
        )
    server = (
        '<g transform="translate(4 110)">'
        '<rect x="0" y="0" width="9" height="3.6" rx="1" fill="#dbe7f3"/><rect x="0" y="4.6" width="9" height="3.6" rx="1" fill="#c3d3e4"/>'
        '<rect x="0" y="9.2" width="9" height="3.6" rx="1" fill="#aebfd3"/>'
        '<circle cx="7.2" cy="1.8" r=".55" fill="#0f6cbd"/><circle cx="7.2" cy="6.4" r=".55" fill="#0f6cbd"/><circle cx="7.2" cy="11" r=".55" fill="#0f6cbd"/></g>'
    )
    return (
        f'<svg class="hero-art" viewBox="0 0 {w} {h}" width="{w}mm" height="{h}mm" xmlns="http://www.w3.org/2000/svg" aria-hidden="true">'
        '<defs>'
        '<linearGradient id="hg" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="#1a7fd4"/><stop offset=".55" stop-color="#0d5ba6"/><stop offset="1" stop-color="#0a3d78"/></linearGradient>'
        '<radialGradient id="hglow" cx="150" cy="26" r="84" gradientUnits="userSpaceOnUse"><stop offset="0" stop-color="#8fd0ff" stop-opacity=".55"/><stop offset="1" stop-color="#8fd0ff" stop-opacity="0"/></radialGradient>'
        '<linearGradient id="hline" x1="0" y1="0" x2="1" y2="0"><stop offset="0" stop-color="#ffffff" stop-opacity=".35"/><stop offset="1" stop-color="#ffffff" stop-opacity=".9"/></linearGradient>'
        '</defs>'
        f'<rect width="{w}" height="{h}" fill="url(#hg)"/><rect width="{w}" height="{h}" fill="url(#hglow)"/>'
        f'{rings}{grid}{tiles_svg}'
        f'<path d="{path}" fill="none" stroke="url(#hline)" stroke-width="1.1" stroke-linecap="round" stroke-dasharray="0.1 2.4"/>'
        f'<path d="{path}" fill="none" stroke="#ffffff" stroke-opacity=".5" stroke-width=".35"/>'
        f'{particles(nodes)}'
        f'{server}{node_svg}</svg>'
    )


# ----------------------------------------------------------------------------------------------
# Styles
# ----------------------------------------------------------------------------------------------
CSS = r"""
@page {
  size: A4;
  margin: 23mm 17mm 20mm 17mm;
  @top-left { content: "CONTOSO ORDERS  \00B7  SQL SERVER 2014 TO AZURE"; width: 50%; font: 600 6.8pt "Segoe UI", sans-serif; letter-spacing: .09em; color: #616161; vertical-align: bottom; padding-bottom: 3mm; border-bottom: .6pt solid #d1d1d1; }
  @top-right { content: "LIVE MIGRATION REPORT  \00B7  5 DECEMBER 2026"; width: 50%; font: 600 6.8pt "Segoe UI", sans-serif; letter-spacing: .09em; color: #616161; text-align: right; vertical-align: bottom; padding-bottom: 3mm; border-bottom: .6pt solid #d1d1d1; }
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
  --catalyst: #0f6cbd; --modernize: #24292f; --skills: #037579;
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
code { font: 7.6pt/1.4 var(--mono); background: var(--bg3); padding: .15mm 1mm; border-radius: .8mm; color: #2b2b2b; white-space: nowrap; }
.wrapcode code { white-space: normal; overflow-wrap: anywhere; }
h3.cap code, .eyebrow code { text-transform: none; letter-spacing: 0; }
strong { color: var(--ink); font-weight: 600; }
.page { break-before: page; }
.num { text-align: right; font-variant-numeric: tabular-nums; }
.nowrap { white-space: nowrap; }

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
.cv-sub { font: 400 10.6pt/1.48 var(--font); color: #e6f2fd; margin: 0; max-width: 108mm; }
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
.cv-note { max-width: 78mm; text-align: right; }

.kpi { position: relative; padding: 4.6mm 3.6mm 3.4mm; background: #fff; border: .6pt solid var(--line); border-radius: 2.2mm; box-shadow: 0 .4mm 1.2mm rgba(0, 0, 0, .05); overflow: hidden; }
.kpi::before { content: ""; position: absolute; left: 0; right: 0; top: 0; height: 1.3mm; background: var(--kc, var(--brand)); }
.k-val { font: 700 21pt/1 var(--display); letter-spacing: -.02em; color: var(--kc, var(--brand)); margin-bottom: 1.8mm; white-space: nowrap; }
.k-lbl { font-size: 7.6pt; line-height: 1.38; color: var(--ink2); }
.k-blue { --kc: #0f6cbd; } .k-teal { --kc: #037579; } .k-green { --kc: #0e700e; } .k-orange { --kc: #b4470a; } .k-purple { --kc: #5c2d91; } .k-ink { --kc: #24292f; }

/* Page furniture */
.eyebrow { font: 700 7.2pt var(--font); letter-spacing: .15em; text-transform: uppercase; color: var(--brand); margin: 0 0 1.6mm; }
.h-page { font: 700 22pt/1.1 var(--display); letter-spacing: -.015em; color: var(--ink); margin: 0 0 4mm; max-width: 165mm; }
.lead { font: 400 11pt/1.5 var(--font); color: var(--ink2); margin: 0 0 3mm; }
h3 { font: 600 11pt/1.25 var(--display); margin: 5.2mm 0 2mm; }
h3.cap { font: 700 7.2pt var(--font); letter-spacing: .12em; text-transform: uppercase; color: var(--ink3); margin: 4.2mm 0 1.6mm; }
.two { display: grid; grid-template-columns: 1fr 1fr; gap: 6mm; align-items: start; }
.two-wide-left { grid-template-columns: 1.15fr 1fr; }
.small { font-size: 8pt; color: var(--ink3); }
.mt { margin-top: 4mm; }

/* Step header */
.step-head { display: flex; align-items: center; gap: 4mm; padding-bottom: 3.4mm; border-bottom: .8pt solid var(--tc); margin-bottom: 3.6mm; }
.t-catalyst { --tc: var(--catalyst); --tt: #ebf3fc; } .t-modernize { --tc: var(--modernize); --tt: #eef0f2; } .t-skills { --tc: var(--skills); --tt: #e3f5f4; }
.sh-num { flex: none; width: 13mm; height: 13mm; display: grid; place-items: center; border-radius: 3mm; background: var(--tc); color: #fff; font: 700 20pt/1 var(--display); }
.sh-txt { flex: 1; min-width: 0; }
.sh-eyebrow { font: 700 7pt var(--font); letter-spacing: .13em; text-transform: uppercase; color: var(--tc); margin-bottom: .8mm; }
.step-head h2 { font: 700 19pt/1.1 var(--display); letter-spacing: -.012em; }
.progress { display: flex; gap: 1.1mm; flex: none; }
.pd { width: 5mm; height: 5mm; display: grid; place-items: center; border-radius: 50%; font: 700 6.4pt/1 var(--display); border: .6pt solid var(--line2); color: var(--ink4); background: #fff; }
.pd-done { background: var(--tt); border-color: transparent; color: var(--tc); }
.pd-now { background: var(--tc); border-color: var(--tc); color: #fff; box-shadow: 0 0 0 .7mm var(--tt); }
.sh-lead { font: 400 10.4pt/1.5 var(--font); color: var(--ink2); margin: 0 0 3.4mm; }
.strip { display: grid; grid-template-columns: 1.1fr 1.7fr 1.8fr 1.3fr; border: .7pt solid var(--line2); border-radius: 2mm; background: var(--bg2); margin-bottom: 4mm; overflow: hidden; }
.st-cell { padding: 2mm 3mm 2.2mm; border-left: .5pt solid var(--line); }
.st-cell:first-child { border-left: 0; border-top-left-radius: 2mm; box-shadow: inset 1mm 0 0 var(--tc); padding-left: 4mm; }
.st-k { font: 700 6.2pt var(--font); letter-spacing: .12em; text-transform: uppercase; color: var(--ink4); margin-bottom: .5mm; }
.st-v { font: 600 8.2pt/1.3 var(--font); color: var(--ink); }

/* Tables */
.tbl { width: 100%; border-collapse: collapse; margin: 0 0 3.2mm; font-size: 8.3pt; line-height: 1.38; }
.tbl th { text-align: left; font: 700 6.4pt var(--font); letter-spacing: .09em; text-transform: uppercase; color: var(--ink3); padding: 1.7mm 2.4mm 1.5mm; border-bottom: 1pt solid var(--ink); vertical-align: bottom; }
.tbl td { padding: 1.55mm 2.4mm; border-bottom: .5pt solid var(--line); vertical-align: top; }
.tbl tbody tr:nth-child(even) td { background: #f8fafc; }
.tbl tr { break-inside: avoid; }
.tbl th.num, .tbl td.num { text-align: right; }
.tbl td:first-child { color: var(--ink); }
.tbl.keyfirst td:first-child { font-weight: 600; }
.tbl.kv td:first-child, .tbl.kv th:first-child { width: 60%; }
.tbl.cols-task td:first-child, .tbl.cols-task th:first-child { width: 33%; }
.tbl.cols-task td:nth-child(2), .tbl.cols-task th:nth-child(2) { width: 14%; }
.tbl.fc td:first-child, .tbl.fc th:first-child { width: 36mm; white-space: nowrap; }
.nobr { white-space: nowrap; }
.tbl tr.total td { border-top: 1pt solid var(--ink); font-weight: 700; color: var(--ink); background: #fff !important; }
.tbl tr.note td { background: #f2f7fd !important; }
.pill { display: inline-block; padding: .25mm 2mm .3mm; border-radius: 99mm; font: 600 7pt/1.35 var(--font); white-space: nowrap; border: .5pt solid transparent; }
.p-ok { background: var(--ok-tint); color: var(--ok); border-color: var(--ok-line); }
.p-warn { background: var(--warn-tint); color: var(--warn); border-color: var(--warn-line); }
.p-err { background: var(--err-tint); color: var(--err); border-color: var(--err-line); }
.p-info { background: var(--brand-tint); color: var(--brand-dark); border-color: var(--brand-line); }
.p-mute { background: var(--bg3); color: var(--ink3); border-color: var(--line); }
.p-purple { background: var(--purple-tint); color: var(--purple); border-color: var(--purple-line); }

/* Callouts */
.callout { break-inside: avoid; margin: 0 0 4mm; padding: 2.8mm 3.6mm 3mm 4mm; border: .6pt solid var(--cl); border-left: 1.4mm solid var(--cc); border-radius: 0 2mm 2mm 0; background: var(--ct); }
.c-title { font: 700 6.8pt var(--font); letter-spacing: .12em; text-transform: uppercase; color: var(--cc); margin-bottom: 1mm; }
.c-body { font-size: 8.7pt; line-height: 1.48; color: var(--ink2); }
.c-body p { margin: 0 0 1.6mm; } .c-body p:last-child { margin-bottom: 0; }
.c-note { --cc: var(--brand); --ct: var(--brand-tint); --cl: var(--brand-line); }
.c-important { --cc: var(--purple); --ct: var(--purple-tint); --cl: var(--purple-line); }
.c-warning { --cc: #b4470a; --ct: #fff7f0; --cl: #fdcfb4; }
.c-success { --cc: var(--ok); --ct: var(--ok-tint); --cl: var(--ok-line); }
.c-danger { --cc: var(--err); --ct: var(--err-tint); --cl: var(--err-line); }

/* Code */
.code { margin: 0 0 3.6mm; padding: 2.4mm 3.2mm; background: #f6f8fa; border: .6pt solid var(--line); border-radius: 1.8mm; font: 7.1pt/1.5 var(--mono); color: #24292f; white-space: pre-wrap; overflow-wrap: anywhere; break-inside: avoid; }
.code code { font: inherit; background: none; padding: 0; white-space: inherit; }
.diff .d-add, .diff .d-del, .diff .d-ctx { display: block; margin: 0 -3.2mm; padding: 0 3.2mm; }
.diff .d-add { background: #e3f4e3; color: #0b5d0b; } .diff .d-del { background: #fbe4e6; color: #8e0c18; }
.code.tight { font-size: 6.6pt; }

/* Figures */
.fig { margin: 0 0 4mm; padding: 3mm 3mm 2.2mm; border: .6pt solid var(--line); border-radius: 2.4mm; background: #fff; box-shadow: 0 .4mm 1.4mm rgba(0, 0, 0, .05); break-inside: avoid; }
.fig img { display: block; width: 100%; height: auto; }
.fig figcaption { margin-top: 1.8mm; font-size: 7.4pt; color: var(--ink3); text-align: center; }
.fig.shot { padding: 2mm; }

/* Cards */
.cards3 { display: grid; grid-template-columns: repeat(3, 1fr); gap: 3.4mm; margin: 0 0 4.4mm; }
.card { break-inside: avoid; padding: 3.4mm 3.6mm; background: #fff; border: .6pt solid var(--line); border-top: 1.3mm solid var(--tc, var(--brand)); border-radius: 2mm; box-shadow: 0 .4mm 1.2mm rgba(0, 0, 0, .05); }
.card h4 { font: 700 10pt/1.2 var(--display); color: var(--ink); margin-bottom: .6mm; }
.card .steps { font: 700 6.4pt var(--font); letter-spacing: .12em; text-transform: uppercase; color: var(--tc, var(--brand)); margin-bottom: 2.2mm; }
.card dl { margin: 0; }
.card dt { font: 700 6.2pt var(--font); letter-spacing: .1em; text-transform: uppercase; color: var(--ink4); margin: 2mm 0 .4mm; }
.card dd { margin: 0; font-size: 8.1pt; line-height: 1.42; color: var(--ink2); }
.card dd.doc { font: 5.9pt/1.4 var(--mono); overflow-wrap: anywhere; }
.card dd.doc a, a.lnk { color: var(--brand); text-decoration: underline; text-decoration-thickness: .4pt; }
.finding { display: grid; grid-template-columns: 8mm 1fr; gap: 3mm; margin: 0 0 3.4mm; break-inside: avoid; }
.finding .fn { width: 8mm; height: 8mm; display: grid; place-items: center; border-radius: 50%; background: var(--brand); color: #fff; font: 700 11pt/1 var(--display); }
.finding h4 { font: 700 10pt/1.25 var(--display); color: var(--ink); margin: .3mm 0 .6mm; }
.finding p { margin: 0; font-size: 8.5pt; line-height: 1.46; }
.problems { display: grid; grid-template-columns: repeat(3, 1fr); gap: 3.2mm; margin: 0 0 4mm; }
.problem { padding: 3mm 3.2mm; background: #fff; border: .6pt solid var(--line); border-radius: 2mm; break-inside: avoid; }
.problem .pn { display: inline-grid; place-items: center; width: 5.2mm; height: 5.2mm; border-radius: 50%; background: #d13438; color: #fff; font: 700 7.6pt/1 var(--display); margin-bottom: 1.6mm; }
.problem h4 { font: 700 9.2pt/1.25 var(--display); margin-bottom: .8mm; }
.problem p { margin: 0; font-size: 8.1pt; line-height: 1.42; }
.chips { display: flex; flex-wrap: wrap; gap: 1.8mm; margin: 0 0 4mm; }
.chip { padding: .8mm 2.6mm; background: var(--bg3); border: .5pt solid var(--line); border-radius: 99mm; font: 600 7.3pt/1.4 var(--font); color: var(--ink2); }
.terms { display: grid; grid-template-columns: repeat(3, 1fr); gap: 2.6mm; margin: 0 0 3mm; }
.term { padding: 2.4mm 3mm; background: var(--bg2); border: .5pt solid var(--line); border-radius: 1.8mm; break-inside: avoid; }
.term .tk { font: 700 6.2pt var(--font); letter-spacing: .12em; text-transform: uppercase; color: var(--brand); margin-bottom: .6mm; }
.term .tv { font-size: 8.1pt; line-height: 1.38; color: var(--ink); }

/* Timeline */
.timeline { margin: 0 0 3mm; padding: 0; list-style: none; position: relative; }
.timeline::before { content: ""; position: absolute; left: 20.9mm; top: 1.5mm; bottom: 1.5mm; width: .6pt; background: var(--line2); }
.timeline li { position: relative; display: grid; grid-template-columns: 16mm 1fr; gap: 9mm; padding: .9mm 0; break-inside: avoid; }
.timeline .tm { font: 600 7.6pt/1.5 var(--mono); color: var(--ink); text-align: right; white-space: nowrap; }
.timeline .tx { position: relative; font-size: 8.5pt; line-height: 1.42; }
.timeline .tx::before { content: ""; position: absolute; left: -5mm; top: 1.3mm; width: 2.4mm; height: 2.4mm; border-radius: 50%; background: var(--dc, var(--brand)); box-shadow: 0 0 0 .8mm #fff; }
.timeline .tx b { color: var(--ink); font-weight: 600; }
.timeline li.t-catalyst { --dc: var(--catalyst); } .timeline li.t-modernize { --dc: var(--modernize); } .timeline li.t-skills { --dc: var(--skills); }
.timeline li.big .tm { font-size: 8.2pt; color: var(--brand-dark); }
.timeline li.big .tx::before { width: 3.2mm; height: 3.2mm; left: -5.4mm; top: .9mm; box-shadow: 0 0 0 .9mm #fff, 0 0 0 1.5mm var(--brand-line); }

/* Prerequisite tiles */
.tiles { display: grid; grid-template-columns: repeat(7, 1fr); gap: 1.4mm; margin: 0 0 2.4mm; }
.tile { padding: 1.2mm 0; text-align: center; font: 600 6.6pt/1.2 var(--mono); border-radius: 1.2mm; border: .5pt solid transparent; }
.s-confirmed { background: var(--ok-tint); color: var(--ok); border-color: var(--ok-line); }
.s-not_applicable { background: var(--bg3); color: var(--ink3); border-color: var(--line); }
.s-unknown { background: var(--warn-tint); color: var(--warn); border-color: var(--warn-line); }
.s-missing { background: var(--err-tint); color: var(--err); border-color: var(--err-line); }
.cchip { display: inline-block; margin: 0 1.4mm 1.4mm 0; padding: .5mm 2.4mm; border-radius: 99mm; font: 600 7pt/1.4 var(--font); border: .5pt solid transparent; }
.cchip b { font: 700 8pt var(--display); margin-right: .6mm; }
.verdict-row { display: grid; grid-template-columns: 1fr 9mm 1fr; align-items: center; gap: 2mm; margin: 0 0 3mm; }
.vbox { padding: 3mm 3.4mm; border: .6pt solid var(--line); border-radius: 2mm; background: #fff; }
.vbox .vk { font: 700 6.4pt var(--font); letter-spacing: .12em; text-transform: uppercase; color: var(--ink4); margin-bottom: .8mm; }
.vbox .vv { font: 700 10pt var(--display); margin-bottom: 2.2mm; }
.v-block .vv { color: var(--err); } .v-go .vv { color: var(--warn); }
.arrow { text-align: center; font: 700 14pt var(--display); color: var(--ink4); }

/* Validation visual */
.chart { margin: 0 0 3.4mm; }
.bar-row { display: grid; grid-template-columns: 58mm 1fr 18mm; align-items: center; gap: 3mm; margin: 0 0 1.4mm; font-size: 8pt; }
.bar-row .bl { color: var(--ink); }
.bar-row .bl span { color: var(--ink4); font-size: 7.2pt; }
.bar { position: relative; height: 3.8mm; border-radius: 1mm; background: var(--bg3); overflow: hidden; }
.bar i { position: absolute; left: 0; top: 0; bottom: 0; background: var(--bc, #0f6cbd); border-radius: 1mm; }
.bar-row .bv { font: 600 7.6pt var(--mono); color: var(--ink); text-align: right; white-space: nowrap; }
.mini-tl { display: grid; grid-template-columns: 1fr 1fr 1fr; gap: 0; position: relative; margin: 1mm 0 3.6mm; }
.mini-tl .mt-i { position: relative; padding-top: 5.4mm; text-align: center; font-size: 7.6pt; line-height: 1.35; }
.mini-tl .mt-i::before { content: ""; position: absolute; left: 50%; top: 1mm; width: 3.2mm; height: 3.2mm; margin-left: -1.6mm; border-radius: 50%; background: var(--c, var(--brand)); box-shadow: 0 0 0 .9mm #fff; z-index: 1; }
.mini-tl::before { content: ""; position: absolute; left: 16.6%; right: 16.6%; top: 2.5mm; height: .8pt; background: var(--line2); }
.mini-tl b { display: block; font: 600 8pt var(--mono); color: var(--ink); }

/* Security matrix */
.matrix td:nth-child(2) { color: var(--ink3); }
.matrix td:nth-child(3) { color: var(--ink); background: #f3faf3 !important; }
.matrix td:nth-child(3)::before { content: "\2713"; color: var(--ok); font-weight: 700; margin-right: 1.6mm; }
.sign { padding: 3.2mm 4mm; border: .8pt solid var(--ok-line); border-radius: 2mm; background: #f4fbf4; display: grid; grid-template-columns: auto 1fr; gap: 4mm; align-items: center; break-inside: avoid; }
.sign .sv { font: 700 10pt var(--display); color: var(--ok); }
.docfoot { margin-top: 5mm; padding-top: 3mm; border-top: .6pt solid var(--line); font-size: 7.4pt; color: var(--ink3); }
.decide { display: grid; grid-template-columns: repeat(4, 1fr); border: .7pt solid var(--line2); border-radius: 2mm; background: var(--bg2); margin: 0 0 4mm; overflow: hidden; }
.decide > div { padding: 2.6mm 3.2mm; border-left: .5pt solid var(--line); }
.decide > div:first-child { border-left: 0; }
.decide .dk { font: 700 6.2pt var(--font); letter-spacing: .12em; text-transform: uppercase; color: var(--brand); margin-bottom: .8mm; }
.decide .dv { font: 600 8.6pt/1.3 var(--font); color: var(--ink); }
.cv-toc { margin-top: 6mm; display: grid; grid-template-columns: repeat(6, 1fr); gap: 0; border-top: .7pt solid var(--line2); }
.cv-toc div { padding: 2.4mm 2mm 0 0; font-size: 7.2pt; line-height: 1.3; color: var(--ink2); }
.cv-toc b { display: block; font: 700 11pt var(--display); color: var(--brand); margin-bottom: .6mm; }
.tbl.dense { font-size: 7.8pt; margin-bottom: 2mm; }
.tbl.dense td { padding: .75mm 2.4mm; }
.tbl.dense td:first-child { width: 62mm; }
.tbl.files code { font-size: 6.8pt; }
.fig.narrow { width: 76%; margin-left: auto; margin-right: auto; }
.fig.shot.narrow { width: 70%; }
"""


# ----------------------------------------------------------------------------------------------
# Pages
# ----------------------------------------------------------------------------------------------
def page_cover(toc):
    mark = "".join(f'<i style="background:{c}"></i>' for c in ("#0f6cbd", "#24292f", "#037579", "#c8c6c4"))
    meta = [
        ("Source", "CONTOSO-SQL14", "Windows Server 2019, SQL Server 2014 SP3 Express, IIS 10"),
        ("Target", "SQL Managed Instance and App Service", "fgicat-sqlmi-pl7gxq, fgicat-orders-pl7gxq"),
        ("Method", "Azure DMS offline", "Managed identity over private, keyless storage"),
        ("Run", "5 December 2026", "Sweden Central, all times UTC. Assessment on 4 December"),
    ]
    meta_html = "".join(f'<div><div class="mk">{k}</div><div class="mv">{esc(v)}</div><div class="ms">{esc(s)}</div></div>' for k, v, s in meta)
    kpis = (
        kpi("3 min 00 s", "Azure DMS offline restore of both databases", "blue")
        + kpi("8 min 47 s", "Offline window from freeze to live website", "teal")
        + kpi("12 min 45 s", "Freeze to validated, under 15 minutes", "green")
        + kpi("100%", "Row match on all 5 tables, 23,814 of 23,814 rows", "purple")
    )
    tools = "".join(f'<span class="cv-tool"><i style="background:{c}"></i>{n}</span>' for c, n in (("#0f6cbd", "Azure Catalyst"), ("#24292f", "GitHub Copilot Modernize CLI"), ("#037579", "Microsoft SQL migration skills")))
    toc_html = "".join(f"<div><b>{esc(pages)}</b>{esc(title)}</div>" for pages, title in toc)
    return f"""
<section class="cover">
  <div class="cv-top"><div class="cv-brand"><span class="cv-mark">{mark}</span>Customer case study &nbsp;·&nbsp; Azure migration</div><div>December 2026</div></div>
  <div class="cv-hero">{hero_svg()}
    <div class="cv-hero-text">
      <div class="cv-eyebrow">Contoso Orders &nbsp;·&nbsp; Live migration report</div>
      <h1 class="cv-title">From SQL Server 2014<br>to Azure PaaS</h1>
      <p class="cv-sub">One private server, two databases and a website move to Azure SQL Managed Instance and App Service, using three tools that each see what the other two cannot.</p>
    </div>
  </div>
  <div class="cv-meta">{meta_html}</div>
  <div class="cv-kpis">{kpis}</div>
  <div class="cv-toc">{toc_html}</div>
  <div class="cv-foot"><div class="cv-tools">{tools}</div><div class="cv-note">Contoso is a fictional customer. The Azure resources and every number in this report come from the live run of 5 December 2026, after discovery and assessment on 4 December.</div></div>
</section>"""


def page_summary():
    rows = [
        ("Restore of both databases, Azure DMS offline", "3 min 00 s"),
        ("Offline window, freeze to website live", "8 min 47 s"),
        ("Freeze to validated", "12 min 45 s"),
        ("Rows matched, source against target", "23,814 of 23,814 in 5 tables"),
        ("Credentials left anywhere", "0"),
        ("CVEs fixed, left in 41 packages", "2, 0"),
        ("Go decision", "`unknown_requires_assessment`, 0 missing, then a human Go"),
        ("Evidence records verified", "18 of 20, with sha256"),
    ]
    return f"""
<section class="page">
  <div class="eyebrow">Executive summary</div>
  <h1 class="h-page">From freeze to validated in 12 min 45 s, with every row matching</h1>
  <p class="lead">Contoso Orders took its orders on one private Windows Server 2019 machine. That machine ran SQL Server 2014 Express, out of extended support since July 2024, next to an ASP.NET MVC 5 website whose SQL password sat in `Web.config`.</p>
  <p>On 5 December 2026 both databases and the website moved to Azure SQL Managed Instance and Azure App Service. The old site froze at 13:46:33 and the new website went live at 13:55:20, an offline window of 8 min 47 s. Azure DMS restored the databases in 3 min 00 s over a private storage account that has no keys. The validation snapshot at 13:59:18 matched all 23,814 rows across the 5 tables with 0 difference. The new website reaches its database with a managed identity, and the chain contains no password, storage key or SAS token.</p>

  <div class="two two-wide-left mt">
    <div>
      <h3 class="cap" style="margin-top:0">Three findings that shaped the result</h3>
      <div class="finding"><div class="fn">1</div><div><h4>The deciding fact sat inside the database</h4><p>A cross-database view and Service Broker rule out Azure SQL Database. Modernize CLI, which cannot see inside SQL Server, defaulted to it. Catalyst raised the flag, the SQL skills made the decision, and Modernize CLI then planned for Managed Instance.</p></div></div>
      <div class="finding"><div class="fn" style="background:#037579">2</div><div><h4>No layer keeps a password</h4><p>The website signs in with its managed identity, Managed Instance accepts Entra only, DMS reads private storage with the instance's own identity, and 2 CVEs are patched.</p></div></div>
      <div class="finding"><div class="fn" style="background:#5c2d91">3</div><div><h4>Step 6 matched every row</h4><p>All 5 tables match, 23,814 of 23,814 rows. The skill still wants a second read pass before formal wave sign-off, because the target has accepted writes since cutover.</p></div></div>
    </div>
    <div>
      <h3 class="cap" style="margin-top:0">The result in numbers</h3>
      {table(["Measure", "Result"], [[a, b] for a, b in rows], cls="keyfirst kv")}
    </div>
  </div>

  <h3 class="cap">The decision at a glance</h3>
  <div class="decide">
    <div><div class="dk">Target</div><div class="dv">Azure SQL Managed Instance, General Purpose, 4 vCores</div></div>
    <div><div class="dk">Method</div><div class="dv">Azure DMS offline, orchestrated by the Catalyst wave</div></div>
    <div><div class="dk">Identity</div><div class="dv">Entra only. Managed identity, no SQL login</div></div>
    <div><div class="dk">Safety net</div><div class="dv">Rollback by Reset. 30 minute decision deadline</div></div>
  </div>
  {callout("note", "How to read this report", "<p>Each step has the same shape: what the tool read, what it produced, what went wrong and how it was fixed. Artifact names such as `05-backup.json` refer to files in the repository that hold the evidence. Times are UTC.</p>")}
</section>"""


def page_situation():
    terms = [
        ("Outage", "One planned offline window of up to 1 hour, on a Sunday"),
        ("Data loss", "RPO 0: the source is frozen before the last backup, so no order is lost"),
        ("Recovery", "RTO 1 hour, on Azure or back on the old server"),
        ("Platform", "Fully managed PaaS for database and website, Sweden Central"),
        ("Identity", "Entra authentication only on the target, so no SQL login"),
        ("Scope", "Keep ASP.NET MVC 5 on .NET Framework 4.7.2"),
    ]
    terms_html = "".join(f'<div class="term"><div class="tk">{esc(k)}</div><div class="tv">{esc(v)}</div></div>' for k, v in terms)
    sql = (
        "CREATE VIEW dbo.vCustomerHistory AS\n"
        "SELECT o.OrderId, o.CustomerId, o.OrderDate, o.Status, o.Total, CAST(0 AS bit) AS IsArchived\n"
        "FROM dbo.Orders AS o\n"
        "UNION ALL\n"
        "SELECT a.OrderId, a.CustomerId, a.OrderDate, a.Status, a.Total, CAST(1 AS bit) AS IsArchived\n"
        "FROM ContosoArchive.dbo.ArchivedOrders AS a;"
    )
    return f"""
<section class="page">
  <div class="eyebrow">The starting point</div>
  <h1 class="h-page">One server, one password, one hidden trap</h1>
  {figure(diagram("architecture-before.svg", "Before: one server with IIS and SQL Server 2014 Express"), "Figure 1. Before: everything on one private server, with a password in `Web.config`.")}
  <div class="decide">
    <div><div class="dk">Server</div><div class="dv">Windows Server 2019, 2 cores, 3.9 GB</div></div>
    <div><div class="dk">Database</div><div class="dv">SQL Server 2014 SP3 Express, 17 logins</div></div>
    <div><div class="dk">Website</div><div class="dv">IIS 10, ASP.NET MVC 5, .NET Framework 4.7.2</div></div>
    <div><div class="dk">Activity</div><div class="dv">2 databases of 6 MB, 130 new orders in 24 h</div></div>
  </div>
  <div class="problems">
    <div class="problem"><div class="pn">1</div><h4>End of support</h4><p>SQL Server 2014 SP3 Express left extended support in July 2024 and no longer receives security patches.</p></div>
    <div class="problem"><div class="pn">2</div><h4>A password in a file</h4><p>The site signs in as the SQL login `contoso_app`. The repository holds a placeholder, and the deployment writes the real password into `Web.config`.</p></div>
    <div class="problem"><div class="pn">3</div><h4>Everything on one box</h4><p>IIS and SQL Server share one server, and a view joins the two databases.</p></div>
  </div>
  <div class="two two-wide-left">
    <div>{callout("warning", "The undocumented trap", "<p>`dbo.vCustomerHistory` in `ContosoOrders` reads `ContosoArchive.dbo.ArchivedOrders` with a three-part name, and Service Broker is enabled on both databases. A code scan reports neither, and Azure SQL Database supports neither. Catalyst rates it `ConditionallySuitable` and the SQL recommendation rules it `unsupported`.</p>")}</div>
    <div>{code_block(sql)}</div>
  </div>
  <h3 class="cap" style="margin-top:2mm">Contoso's terms <span style="text-transform:none;letter-spacing:0;font-weight:500">(simulated interview with the IT manager and DBA, the only hand-written input of the chain)</span></h3>
  <div class="terms">{terms_html}</div>
</section>"""


def page_tools():
    def card(tool, name, steps, sees, does, cannot, url):
        return (
            f'<div class="card" style="--tc:{TOOL[tool]}"><h4>{esc(name)}</h4><div class="steps">{esc(steps)}</div><dl>'
            f"<dt>Sees</dt><dd>{m(sees)}</dd><dt>Does</dt><dd>{m(does)}</dd><dt>Cannot do alone</dt><dd>{m(cannot)}</dd>"
            f'<dt>Documentation</dt><dd class="doc"><a href="{esc(url)}">{esc(url)}</a></dd></dl></div>'
        )

    cards = (
        card("catalyst", "Azure Catalyst", "Azure Migrate · Steps 1 and 5", "Servers, SQL Server, databases, IIS, dependencies, performance and cost, with or without source code", "Assesses, plans waves and runs Azure DMS offline", "Read or change what the application code does with its connection", URL_CATALYST)
        + card("modernize", "Modernize CLI", "GitHub Copilot · Steps 2 and 4", "Source code in .NET, Java and JS/TS: `Web.config`, packages, OS calls, SQL authentication", "Rewrites it for Azure (managed identity, secrets, framework upgrades) and opens pull requests", "See servers, IIS or anything inside SQL Server", URL_MODERNIZE)
        + card("skills", "SQL migration skills", "Copilot plugin · Steps 3, 5 and 6", "Nothing on their own. They read what the other two produced, plus the customer's answers", "Pick target and method, check prerequisites before Go, compare data after cutover", "Discover an estate or change a line of code", URL_SKILLS)
    )
    rows = [
        ["Where should the database go?", f'{pill("Managed Instance Suitable", "ok")} {pill("SQL Database ConditionallySuitable", "warn")}', f'{pill("Azure SQL Database", "err")} its default; it cannot see the instance', f'{pill("SQL Managed Instance", "ok")} via DMS offline. SQL Database `unsupported`'],
        ["What must change in the code?", "Out of scope", "A plaintext SQL login and `System.Data.SqlClient`, 31 occurrences", "Tracks the website's connection strings as open item `COM-009` for an Entra-only target"],
        ["Can we start?", "Provides the wave that runs the move", "Out of scope", f'{pill("unknown_requires_assessment", "warn")} with 0 missing, then a human Go'],
        ["Did the data arrive?", "Runs DMS", "Out of scope", "Row counts per table: all 5 tables identical, 23,814 of 23,814 rows"],
    ]
    return f"""
<section class="page">
  <div class="eyebrow">Why three tools</div>
  <h1 class="h-page">Each tool sees what the other two miss</h1>
  <p class="lead"><a class="lnk" href="{URL_CATALYST}">Azure Catalyst</a> sees and migrates what runs in production. <a class="lnk" href="{URL_MODERNIZE}">GitHub Copilot Modernize CLI</a> reads and transforms source code. The <a class="lnk" href="{URL_SKILLS}">Microsoft SQL migration skills</a> decide and prove.</p>
  <div class="cards3 mt">{cards}</div>
  <h3 class="cap">What each one said about the same estate</h3>
  {table(["Question", "Azure Catalyst", "Modernize CLI", "SQL skills"], rows, cls="keyfirst")}
  {callout("important", "Why the combination matters", "<p>Run alone on the source code, Modernize CLI picks <strong>Azure SQL Database</strong> as the target, with a directional estimate of about $57 a month. Catalyst alone flags the problem but has no link to the code that must change.</p><p>Together, the two avoid a broken target: the Catalyst findings and the code report go into the SQL skills, which choose Managed Instance, and that choice goes back to Modernize CLI as the target of its plan.</p>")}
  <h3 class="cap">How the steps connect</h3>
  <p>Each step reads only what the previous steps wrote. `scripts/build-input.ps1` builds every input from earlier outputs, and `artifacts/chain.json` records what each step read and wrote by sha256. When an output is missing, the step does not run and names the step that comes first.</p>
</section>"""


def page_overview():
    steps = [
        ("1. Discover", "Azure Catalyst", "Inventory, Azure SQL assessment `contoso-orders-sql-sql`, wave plan"),
        ("2. Read the code", "Modernize CLI", "Code report with 5 findings"),
        ("3. Decide", "SQL skills", "Recommendation and baseline prerequisite plan"),
        ("4. Adapt the code", "Modernize CLI", "Plan `to-azure`, two successful tasks, pull request #3 (4 December)"),
        ("5. Migrate", "SQL skills, then Catalyst and DMS", "Go decision, freeze, backups, restore, cutover"),
        ("6. Check", "SQL skills", "Row count validation report"),
    ]
    runs = [
        ("2", "Modernize CLI assess", "modernize", "assess", "39 s"),
        ("3", "recommend-migration-path", "skills", "recommend", "7 min 15 s"),
        ("3", "prerequisite plan, baseline", "skills", "prerequisites", "7 min 47 s"),
        ("4", "Modernize CLI plan", "modernize", "plan", "1 min 13 s"),
        ("4", "Modernize CLI execute", "modernize", "execute", "5 min 15 s"),
        ("5", "prerequisite plan with evidence", "skills", "evidence", "8 min 15 s"),
        ("6", "validate-post-migration-data", "skills", "validate", "5 min 7 s"),
    ]
    top = max(RUN["cli"].values())
    chart = "".join(
        f'<div class="bar-row"><div class="bl">Step {s} <span>{esc(label)}</span></div><div class="bar"><i style="width:{RUN["cli"][key] / top * 100:.1f}%;--bc:{TOOL[tool]}"></i></div><div class="bv">{esc(t)}</div></div>'
        for s, label, tool, key, t in runs
    )
    tl = [
        ("19:02", "t-catalyst", "The day before (4 December), the Azure SQL assessment `contoso-orders-sql-sql` is ready", False),
        ("12:17", "t-modernize", "Modernize CLI starts reading the code at tag `legacy-2014`", False),
        ("12:23", "t-skills", "`recommend-migration-path` starts and settles on Managed Instance via DMS offline", False),
        ("12:38", "t-skills", "The first prerequisite plan says `unknown_requires_assessment`, 0 missing", False),
        ("12:57", "t-modernize", "Modernize CLI plans `to-azure` again, then executes it from 13:02", False),
        ("13:36", "t-skills", "The evidence register feeds the Go plan: `unknown_requires_assessment`, 10 unknown", False),
        ("13:46", "t-catalyst", "**Freeze.** The old site shows a maintenance page", True),
        ("13:49", "t-catalyst", "Checksummed backups land in private storage", False),
        ("13:52", "t-catalyst", "DMS has both databases Online on SQL Managed Instance", False),
        ("13:55", "t-catalyst", "**The new website goes live** on Azure SQL Managed Instance", True),
        ("13:59", "t-skills", "Row count snapshot for Step 6: 23,814 = 23,814", False),
    ]
    tl_html = "".join(f'<li class="{c}{" big" if big else ""}"><div class="tm">{t}</div><div class="tx">{m(x)}</div></li>' for t, c, x, big in tl)
    return f"""
<section class="page">
  <div class="eyebrow">The six steps at a glance</div>
  <h1 class="h-page">Six steps, three tools, one day</h1>
  {figure(diagram("architecture-flow.svg", "The demo in 6 steps: discover, read the code, decide, adapt the code, migrate, check"), "Figure 2. Each step reads only what the previous steps wrote.")}
  {table(["Step", "Tool", "Produces"], [[a, b, c] for a, b, c in steps], cls="keyfirst")}
  <h3 class="cap">Where the tool time went in this run <span style="text-transform:none;letter-spacing:0;font-weight:500">(the stage plan budgets 35 minutes)</span></h3>
  <div class="chart">{chart}</div>
  <h3 class="cap">5 December 2026, in UTC</h3>
  <ul class="timeline">{tl_html}</ul>
</section>"""


def page_step1():
    inv = [
        ["Server", "`CONTOSO-SQL14`", "Windows Server 2019 Datacenter (10.0.17763), 2 cores, 3.9 GB of memory, 19 software items"],
        ["SQL Server", "`MSSQLSERVER`", "SQL Server 2014 Express, build 12.3.6024.0, `OutOfSupport`, 2 user databases (12 MB), 17 logins, not clustered"],
        ["Databases", "`ContosoOrders`, `ContosoArchive`", "6 MB each, compatibility level 120, `Online`"],
        ["Web server", "IIS 10", "`ContosoOrders` and `Default Web Site`, both .NET 4.7.03190"],
    ]
    ok, cw = pill("Suitable", "ok"), None
    rows = [
        ["Instance `MSSQLSERVER`", f'{ok} <span class="small">warning `TraceFlags`</span>', f'{pill("ConditionallySuitable", "warn")} <span class="small">warning `TraceFlags`</span>'],
        ["Database `ContosoArchive`", ok, f'{pill("ConditionallySuitable", "warn")} <span class="small">`ServiceBroker`</span>'],
        ["Database `ContosoOrders`", ok, f'{pill("ConditionallySuitable", "warn")} <span class="small">`CrossDatabaseReferences`, `ServiceBroker`</span>'],
    ]
    return f"""
<section class="page">
  {step_head(1, "Discover what runs in production", "Catalyst starts from the running estate. Its appliance reads the server over WinRM and SQL and sends metadata out over HTTPS.")}
  {strip([("Tool", "Azure Catalyst"), ("Reads", "`CONTOSO-SQL14` through the appliance"), ("Produces", "Inventory, Azure SQL assessment, wave plan"), ("Ready", "19:02 on 4 December")])}
  <p>The project `contoso-catalyst` lives in resource group `FGI-CATALYSTDEMO`. The appliance `CONTOSO-APPL` (10.10.2.10) sits in the customer network and reads `CONTOSO-SQL14` (10.10.1.10). It was installed with the Physical scenario, so it runs without the Azure guest agent, like a machine at a customer site.</p>
  <h3 class="cap">What Catalyst discovered</h3>
  {table(["Layer", "Discovered", "Measured details"], inv, cls="keyfirst")}
  <h3 class="cap">Azure SQL assessment `contoso-orders-sql-sql`, sized as on-premises with 100% confidence</h3>
  {table(["Entity", "Azure SQL Managed Instance", "Azure SQL Database"], rows, cls="keyfirst")}
  <p>At the instance level SQL Server on Azure VM is also Suitable. Catalyst recommends Managed Instance for the `PaaSPreferred` and `PaaSCentric` strategies and generated the wave `Wave1-WavePlan_contoso-orders-sql_PaaSPreferred` (`ReadyForExecution`), which Step 5 drives.</p>
  {callout("note", "Guest discovery on a physical appliance", "<p>The first script set the guest discovery switch to <strong>Automatic</strong>, the value used on VMware and Hyper-V appliances. A physical appliance expects <strong>Manual</strong>, and Catalyst answered with error 952 (`An invalid parameter 'Unknown' was passed`) on the dependency analysis of `CONTOSO-SQL14`.</p><p>Turning the switch off and on in the configuration page put Manual back. Two minutes after the appliance VM restarted, Catalyst showed the software inventory, then SQL Server with both databases and the IIS sites. The `Appliance` phase now checks the setting on every run.</p>")}
</section>"""


def page_step2():
    findings = [
        ["SQL database connection detected", pill("Potential", "warn"), "1", "`ContosoOrders\\Web.config`"],
        ["Local OS environment access detected", pill("Potential", "warn"), "1", "`App_Code\\OrdersRepository.cs`"],
        ["`System.Data.SqlClient` dependency detected", pill("Optional", "mute"), "31", "`OrdersRepository.cs`, `Web.config`"],
        ["Connection strings without configuration builders", pill("Optional", "mute"), "1", "`ContosoOrders\\Web.config`"],
        ["Static content detected", pill("Optional", "mute"), "1", "`ContosoOrders.csproj`"],
    ]
    recs = [
        ["SQL Server to Azure SQL Database", f'{pill("Overridden", "err")} Step 3 chose Azure SQL Managed Instance'],
        ["Plaintext credentials to Key Vault with managed identity", f'{pill("Simplified", "ok")} Managed identity only, so no secret is left to store'],
        ["Compute on App Service", f'{pill("Kept", "ok")} The existing App Service (Windows)'],
        ["Upgrade .NET Framework 4.7.2 to .NET 10", f'{pill("Declined", "mute")} Contoso keeps ASP.NET MVC 5 in this wave'],
        ["Local file system to Blob Storage", f'{pill("Not changed", "mute")} Left as is in this wave'],
    ]
    conn = (
        '<add name="ContosoOrders"\n'
        '     connectionString="Server=localhost;Database=ContosoOrders;User Id=contoso_app;Password=__APP_PASSWORD__;Connect Timeout=15"\n'
        '     providerName="System.Data.SqlClient" />'
    )
    return f"""
<section class="page">
  {step_head(2, "Read the code", "Modernize CLI scanned the website exactly as it runs on the old server: tag `legacy-2014` (commit `349b9cc`) in an isolated git worktree, never `main`.")}
  {strip([("Tool", "Modernize CLI v1.0.95"), ("Reads", "`contoso-orders` at tag `legacy-2014`"),   ("Produces", "Code report, 5 findings"), ("Ready", "12:17 on 5 December")])}
    <p>The command was `modernize assess --source . --format markdown` with Claude Haiku 5.5. The assessment task took 29 s, the wrapper 39 s. The report finds <strong>no mandatory blocker</strong>, 2 potential issues and 3 optional ones, and rates the effort Medium.</p>
  <h3 class="cap">Cloud readiness findings</h3>
  {table(["Finding", "Criticality", "Count", "Where"], findings, ["", "", "num", ""], cls="keyfirst")}
  <h3 class="cap">The connection string it flags, as it ships in the 2014 code</h3>
  {code_block(conn, "tight")}
  <p class="small" style="margin-top:-1.6mm">In the repository the password is a placeholder, `__APP_PASSWORD__`. The deployment writes the real value into the file on the server.</p>
  <h3 class="cap">What Modernize CLI recommends, and what this run did with it</h3>
  {table(["Recommendation", "Decision in this run"], recs, cls="keyfirst")}
  {callout("important", "What the code scan cannot see", "<p>The report lists nothing about the cross-database view, and its service recommendation sends the database to Azure SQL Database. For a tool that only sees source code, that is a reasonable answer. Step 3 exists to correct it.</p>")}
</section>"""


def page_step3():
    decisions = [
        ["Target", f'{pill("Azure SQL Managed Instance", "ok")} General Purpose indicated', "Managed PaaS is the stated model, and Managed Instance supports the cross-database view and Service Broker"],
        ["Method", f'{pill("Azure DMS offline", "ok")} orchestrated by the Catalyst waves (`controlPlane: azure-migrate`)', "Fits the 1 hour Sunday window and needs no FULL recovery model and no log chain"],
        ["Best alternative", "SQL Server on Azure VM via native backup and restore", "Wins only if the Blob upload path is blocked or \"no OS or server to manage\" is withdrawn"],
        ["Ruled out as target", pill("SQL Database and Fabric: unsupported", "err"), "Cross-database view and Service Broker on both databases, and Service Broker again on Fabric"],
        ["Set aside", "Azure VMware Solution, Arc-enabled SQL MI, SQL Server container, Arc in-place (`excluded_by_preference`)", "No requirement asks for them"],
        ["Ruled out as method", "MI Link, Log Replay Service, DMS online", "SQL Server 2014 is below 2016 and Express is not supported by MI Link. Both databases use the SIMPLE recovery model, so there is no log chain"],
    ]
    base = prereq_statuses("03-prerequisite-plan.json")
    return f"""
<section class="page">
  {step_head(3, "Decide with the SQL skills", "The skills take what Steps 1 and 2 produced and what Contoso answered, and turn it into a target, a method and a checklist.")}
  {strip([("Tool", "`recommend-migration-path` and `generate-migration-prerequisite-plan`"), ("Reads", "Steps 1 and 2, plus the customer's answers"), ("Produces", "Recommendation and baseline plan"), ("Run time", "7 min 15 s and 7 min 47 s")])}
  <p>`recommend-migration-path` (knowledge base v3.15) builds its profile from the Catalyst discovery and assessment, the Modernize CLI report and the interview, and nothing else. Every field of the profile says where it came from.</p>
  {table(["Question", "Decision", "Why"], decisions, cls="keyfirst")}
  {callout("warning", "Caveats of the recommendation", "<p>The recommendation is `provisional` with confidence `low`. No 7-day performance baseline exists, so the tier is indicated, not certified. Its largest risk: the Blob upload path and the 1 hour offline window are both untested. Step 5 puts both to the test.</p>")}
  <h3 class="cap">The first prerequisite plan: 21 items for path P23, verdict {pill("unknown_requires_assessment", "warn")}</h3>
  <p>`generate-migration-prerequisite-plan` lists what must be ready before Go for Azure SQL Managed Instance with modern DMS offline.</p>
  {tiles(base)}
  <div>{count_chips(RUN["baseline"])}</div>
  <p style="margin-top:1.6mm">None is confirmed and none is known missing. One open item is `COM-009`: the website's connection strings and SQL login must move to managed identity for the Entra-only target. Step 4 does that work.</p>
</section>"""


def page_step4():
    tasks = [
        ["`001-transform-migration-sql-login-to-sqlmi-managed-identity`", pill("Success", "ok"), "`Microsoft.Data.SqlClient` 6.0.2 replaces `System.Data.SqlClient`, and the SQL login and password leave `Web.config`. The `dbo.vCustomerHistory` query, the `usp_CreateOrder` call and the three-part name are untouched"],
        ["`002-security-cve-remediation`", pill("Success", "ok"), "41 NuGet packages scanned, 2 CVEs found and fixed, 0 left"],
        ["`003-deployment-appservice`", pill("Skipped by design", "mute"), "`demo.ps1 -Phase Deploy` publishes the site, so Modernize CLI never touches pre-provisioned Azure resources"],
    ]
    cves = [
        ["CVE-2026-84008", pill("High", "err"), "8.0.0 to 8.0.1", "8.0.2"],
        ["CVE-2026-70162", pill("Medium", "warn"), "8.0.0 to 8.0.1", "8.0.2"],
    ]
    webconfig = [
        '     <add name="ContosoOrders"',
        '-         connectionString="Server=localhost;Database=ContosoOrders;User Id=contoso_app;Password=__APP_PASSWORD__;Connect Timeout=15"',
        '-         providerName="System.Data.SqlClient" />',
        '+         connectionString="Server=tcp:placeholder-managed-instance.placeholder-zone.database.windows.net,1433;Database=ContosoOrders;Authentication=Active Directory Managed Identity;TrustServerCertificate=False;Connect Timeout=15"',
        '+         providerName="Microsoft.Data.SqlClient" />',
    ]
    globalcs = [
        " protected void Application_Start()",
        " {",
        "+    // App Service Entra Easy Auth provides NameIdentifier without the legacy ACS identityprovider claim.",
        "+    AntiForgeryConfig.UniqueClaimTypeIdentifier = ClaimTypes.NameIdentifier;",
        "     ViewEngines.Engines.Clear();",
    ]
    return f"""
<section class="page">
  {step_head(4, "Adapt the code", "Built from the Step 3 recommendation, the plan targets Managed Instance and not Modernize CLI's default. On 4 December the plan took 56 s and execution 7 min 2 s.")}
  {strip([("Tool", "Modernize CLI"), ("Reads", "Step 2 report, Step 3 target, `legacy-2014` worktree"), ("Produces", "Plan `to-azure`, pull request #3 (open: 15 files, 524 added, 70 removed)"), ("Ready", "Deployed 4 December, replayed 5 December")])}
  {table(["Task", "Status", "What changed"], tasks, cls="cols-task wrapcode")}
  <h3 class="cap" style="margin-top:2mm">The connection string now carries an identity instead of a secret</h3>
  {diff_block(webconfig, "tight")}
  <div class="two">
    <div>
      <h3 class="cap" style="margin-top:1mm">Two CVEs, one package</h3>
      {table(["CVE", "Severity", "Vulnerable", "Fix"], cves, cls="wrapcode")}
      <p class="small">`System.Security.Cryptography.Pkcs` 8.0.1 came in through `Microsoft.Data.SqlClient` 6.0.2. Pinning 8.0.2 clears both .NET denial of service advisories. The scan used the GitHub Advisory Database, because the NuGet API was unreachable.</p>
    </div>
    <div>
      <h3 class="cap" style="margin-top:1mm">A third fix, and the 5 December replay</h3>
      <p class="small">A rehearsal on 4 December found that `Microsoft.Data.SqlClient` 6.0.2 is built against Azure.Core 1.38 and Azure.Identity 1.11.4, while the package graph brings 1.46.1 and 1.14.0. On .NET Framework, without binding redirects the first managed identity sign-in throws a `FileLoadException`. The redirects are part of the branch.</p>
      <p class="small">On 5 December the chain ran again from Step 2. The new plan adds a baseline task, and execution stopped after it: 19 frozen test cases, `passUnitTests` false because no unit test project exists. The cutover used the code deployed on 4 December.</p>
    </div>
  </div>
  {callout("note", "One line for Easy Auth", "<p>App Service Entra Easy Auth sets `NameIdentifier` but not the legacy ACS `identityprovider` claim, so `@Html.AntiForgeryToken()` throws on the home page. One line in `Global.cs` fixes it: pushed on 4 December at 22:04:13 and deployed at 22:04:42. The cutover used that build.</p>")}
  {diff_block(globalcs, "tight")}
</section>"""


def page_step5a():
    with_ev = prereq_statuses("03-prerequisite-plan-with-evidence.json")
    base = RUN["baseline"]
    ev = RUN["withEvidence"]
    return f"""
<section class="page">
  {step_head(5, "The Go decision", "The skill ran a second time with an evidence register. It reports how ready the migration is, and a person decides Go.", tool="skills")}
  {strip([("Tool", "`generate-migration-prerequisite-plan` with evidence"), ("Reads", "Evidence register, Steps 1 to 4"), ("Produces", "Go verdict"), ("Run time", "8 min 15 s, from 13:36")])}
  <p>`demo.ps1 -Phase Evidence` collected <strong>20 records, 18 verified and 2 reported</strong>, each with a sha256: the Catalyst assessment and inventory (`EV-001`, `EV-002`), the Modernize CLI code report (`EV-003`), the Prepare checks (`EV-004` to `EV-012`), the rehearsal (`EV-013` to `EV-018`), the Step 4 switch plan (`EV-019`, reported) and the cutover runbook (`EV-020`, reported).</p>
  <div class="verdict-row">
    <div class="vbox v-go"><div class="vk">Step 3 baseline</div><div class="vv">unknown_requires_assessment</div><div>{count_chips(base)}</div></div>
    <div class="arrow">&rarr;</div>
    <div class="vbox v-go"><div class="vk">Step 5 with evidence</div><div class="vv">unknown_requires_assessment</div><div>{count_chips(ev)}</div></div>
  </div>
  {tiles(with_ev)}
  <h3 class="cap">Ten items stayed unknown; none is known to be missing</h3>
  {table(["Item", "What is still open"], [
      ["`COM-001`", "Exact source version, build, edition and OS, and Express confirmed as a DMS backup source"],
      ["`COM-003`, `COM-007`", "The 7-day performance baseline and an approved sizing record"],
      ["`COM-004`", "Least-privilege review of database permissions"],
      ["`COM-006`", "Backup encryption and Always Encrypted status"],
      ["`COM-008`", "RPO restated as a duration, and approved cutover acceptance criteria"],
      ["`COM-009`", "Typed authentication model and an owner-approved switch plan"],
      ["`P23-002`", "`TraceFlags` warning resolved and instance-level T-SQL applied"],
      ["`P23-004`", "Export of the storage grant for the SQL Server service account"],
      ["`P23-008`", "Signed change request that counts the outage from migration start"],
  ], cls="keyfirst fc dense")}
  <div class="two">
    <div>{callout("important", "A person says Go", "<p>The migration lead recorded `go: \"human decision (presenter)\"` in `05-freeze.json`, with the verdict `unknown_requires_assessment` beside it. The skill makes the risk visible. The decision stays with the person who owns the window.</p>")}</div>
    <div>{callout("note", "A rehearsal that used another method", "<p>The rehearsal records (`EV-013` to `EV-018`) come from 4 December, when the databases were restored with Log Replay Service. The live run used Azure DMS offline, the method Step 3 chose.</p>")}</div>
  </div>
</section>"""


def page_step5b():
    b = RUN["backups"]
    return f"""
<section class="page">
  {step_head(5, "Cut over with Azure DMS offline", "", tool="catalyst")}
  {figure(diagram("architecture-during.svg", "During the migration: the appliance, Catalyst, the backups and the code, step by step"), "Figure 3. During the migration, step by step. Both networks stay private, joined by VNet peering that stands in for the customer VPN.").replace('class="fig"', 'class="fig narrow"')}
  <ul class="timeline">
    <li class="t-catalyst big"><div class="tm">13:46:33</div><div class="tx">    <b>Freeze.</b> Maintenance page on the old IIS site, order generator `Disabled`, 0 open SQL sessions, Go recorded.</div></li>
        <li class="t-catalyst"><div class="tm">13:49:07</div><div class="tx"><b>Backup</b> (+2 min 34 s). Full backups `WITH CHECKSUM` and `RESTORE VERIFYONLY`, uploaded with an Entra token to private storage `fgicatstpl7gxq`.</div></li>
    <li class="t-catalyst"><div class="tm">13:50:28</div><div class="tx"><b>Databases created.</b> Azure DMS offline creates both databases on `fgicat-sqlmi-pl7gxq` from private storage.</div></li>
    <li class="t-catalyst"><div class="tm">13:52:07</div><div class="tx"><b>Restore done</b> (+5 min 34 s). `ContosoOrders` and `ContosoArchive` `Online`. The DMS offline restore took 3 min 00 s.</div></li>
    <li class="t-catalyst big"><div class="tm">13:55:20</div><div class="tx"><b>Cutover</b> (+8 min 47 s). The website identity gets read, write and execute on `ContosoOrders` and read on `ContosoArchive`. The "coming soon" page goes. `/Home/Health` answers `ok` on Azure SQL Managed Instance {RUN["miVersion"]}.</div></li>
  </ul>
  {table(["Backup file", "Size", "Tables · rows", "Last LSN", "sha256 (first 12)"], [
      ["`ContosoOrders_full_20261205134906.bak`", "3.47 MB", "4 · 15,814", f"`{b['ContosoOrders']['lastLsn']}`", f"`{b['ContosoOrders']['sha']}`"],
      ["`ContosoArchive_full_20261205134906.bak`", "3.20 MB", "1 · 8,000", f"`{b['ContosoArchive']['lastLsn']}`", f"`{b['ContosoArchive']['sha']}`"],
  ], ["nobr", "nobr", "nobr", "nobr", "nobr"], cls="files")}
  <div class="two">
    <div>{callout("note", "Why DMS runs through the API", "<p>The portal wizard was blocked by the private, keyless storage account: public access is disabled and shared keys are off. The `Restore` phase calls Azure DMS directly (`Microsoft.DataMigration/databaseMigrations`, API `2025-06-30`, service `ContosoDMSDemo`).</p><p>With `authType: ManagedIdentity`, SQL Managed Instance reads each backup folder itself, through its private endpoint, with its system-assigned identity (`Storage Blob Data Reader`). The restore needs no SAS token, storage key or self-hosted integration runtime.</p>")}</div>
    <div>{code_block('''{
  "properties": {
    "kind": "SqlMi",
    "sourceDatabaseName": "ContosoOrders",
    "offlineConfiguration": { "offline": true,
      "lastBackupName": "ContosoOrders_full_...bak" },
    "backupConfiguration": { "sourceLocation": {
      "fileStorageType": "AzureBlob",
      "azureBlob": {
        "authType": "ManagedIdentity",
        "identity": { "type": "SystemAssigned" },
        "blobContainerName": "backups/ContosoOrders",
        "storageAccountResourceId": "<storage id>" } } }
  }
}''', "tight")}</div>
  </div>
</section>"""


def page_step6():
    rows = []
    for key, (src, tgt) in RUN["rows"].items():
        db, _, table_name = key.partition(".")
        diff = tgt - src
        ok = diff == 0
        rows.append({"cls": "", "cells": [f"`{db}`", f"`{table_name}`", f"{src:,}", f"{tgt:,}", f"{diff:+,}" if diff else "0", pill("Pass", "ok")]})
    tot_s = sum(v[0] for v in RUN["rows"].values())
    tot_t = sum(v[1] for v in RUN["rows"].values())
    rows.append({"cls": "total", "cells": ["Total", "5 user tables", f"{tot_s:,}", f"{tot_t:,}", f"{tot_t - tot_s:+,}" if tot_t != tot_s else "0", pill("Passed", "ok")]})
    assert tot_s == tot_t == 23814 and all(s == t for s, t in RUN["rows"].values())

    return f"""
<section class="page">
  {step_head(6, "Check what arrived", "`validate-post-migration-data` compares both sides. Both servers are private, so the `RowCount` queries ran inside `CONTOSO-SQL14`: Windows authentication on SQL Server 2014, an Entra token on Managed Instance.")}
  {strip([("Tool", "`validate-post-migration-data`"), ("Reads", "Freeze, backup, restore and cutover artifacts, plus a row count snapshot"), ("Produces", "`06-validation.md`"), ("Ready", "14:01, run time 5 min 7 s")])}
  <p>The snapshot is from 13:59:18, 12 min 45 s after the freeze and 3 min 58 s after the website went live. The comparison is quiesced on the source, which has been frozen since 13:46:33.</p>
  {table(["Database", "Table", "SQL Server 2014 (frozen)", "SQL Managed Instance", "Difference", "Status"], [r for r in rows], ["", "", "num", "num", "num", ""])}
  <p>All 5 tables arrived with none missing or extra, and every count matches. The source totals equal the row totals taken at backup time (15,814 and 8,000), which supports the frozen reference.</p>
  <h3 class="cap">Freeze to validated: 12 min 45 s</h3>
  <div class="mini-tl">
    <div class="mt-i" style="--c:#0f6cbd"><b>13:46:33</b>Freeze, source quiesced</div>
    <div class="mt-i" style="--c:#5c2d91"><b>13:55:20</b>Website live on SQL MI, 8 min 47 s later</div>
    <div class="mt-i" style="--c:#037579"><b>13:59:18</b>Row count snapshot, 23,814 = 23,814</div>
  </div>
  {callout("note", "Reading the verdict", "<p>The script snapshot passed with 0 difference across all 23,814 rows, and `validate-post-migration-data` still reports the wave as not signed off until a second read pass is captured, because the target has accepted writes since the cutover at 13:55:20.</p>")}
  <div class="sign"><div class="sv">Migration complete</div><div>The databases are on SQL Managed Instance, the website is live on them, and every row matches the frozen source.</div></div>
  <h3 class="cap">Next steps</h3>
  <ol style="margin:0 0 0 4.4mm;padding:0;font-size:8.6pt;line-height:1.5">
    <li>Capture a second read pass on both sides, so the wave can be signed off formally.</li>
    <li>Reconcile the validation's `migratedAt` time (13:50:28, database creation) with the Online times of the restore (13:52:05 and 13:52:07).</li>
    <li>Capture the 7-day performance baseline, so the General Purpose tier can be certified.</li>
    <li>Review pull request #3.</li>
  </ol>
</section>"""


def page_result():
    rows = [
        ["Database login", "SQL login `contoso_app`, password in `Web.config` on the server", "App Service managed identity, `Authentication=Active Directory Managed Identity`"],
        ["Database network", "Reachable on the server network", "SQL Managed Instance with a private endpoint only and Entra authentication only"],
        ["Backup storage", "Not applicable", "`publicNetworkAccess: Disabled` and `allowSharedKeyAccess: false`; access goes through Entra identities"],
        ["Restore path", "Not applicable", "DMS with `authType: ManagedIdentity` and no integration runtime"],
        ["Deployment", "Not applicable", "Kudu zip deploy with an Entra token instead of a publishing password"],
        ["Website access", "HTTP on the intranet", "Microsoft Entra sign-in for tenant accounts, except the anonymous `/Home/Health` status page"],
        ["Dependencies", "2 known CVEs on `System.Security.Cryptography.Pkcs`", "0 known CVEs in 41 packages"],
    ]
    return f"""
<section class="page">
  <div class="eyebrow">The result</div>
  <h1 class="h-page">Passwordless PaaS with a private database</h1>
  {figure(diagram("architecture-after.svg", "After: App Service and SQL Managed Instance on a private network"), "Figure 4. After: App Service with a managed identity reaches SQL Managed Instance over a private network.")}
  <p>The migration completed cleanly. Azure patches and backs up the instance, which holds both databases, so `dbo.vCustomerHistory` keeps working unchanged. The website runs on App Service behind Microsoft Entra Easy Auth, and it talks to the database over VNet integration with its system-assigned identity.</p>
  <h3 class="cap">Security and zero secrets</h3>
  {table(["Surface", "Before", "After"], rows, cls="matrix keyfirst")}
  {callout("success", "Zero public database endpoints, zero keys", "<p>Both `CONTOSO-SQL14` and the Managed Instance are private. The storage account refuses public access and shared keys. Every hop that needs an identity uses a Microsoft Entra identity: the website, the instance, DMS and the deployment.</p>")}
</section>"""


def page_replay():
    shot = f'<img src="{b64(MEDIA / "cockpit.png", "image/png")}" alt="The cockpit with all 6 steps green, the live architecture and the Live CLI panel">'
    reset = [
        ["`CONTOSO-SQL14` online with IIS and background order traffic", "Azure infrastructure, Catalyst discovery, assessment and wave"],
        ["`fgicat-sqlmi-pl7gxq` empty: migrated databases and DMS tracking deleted", "The modernized App Service deployment, its managed identity and the SQL MI login"],
        ["The \"coming soon\" page on App Service", "Code insights, recommendation, prerequisite plans and the `artifacts/runs/<date>/` archive"],
    ]
    left = [
        ["`02-code-insights/`", "Modernize CLI code report"],
        ["`03-recommendation.md`", "Target and method, with the Phase A trace"],
        ["`03-prerequisite-plan.md`", "Baseline plan, verdict `unknown_requires_assessment`"],
        ["`03-evidence/index.md`", "20 evidence records, 18 verified"],
        ["`03-prerequisite-plan-with-evidence.md`", "The Go plan, `unknown_requires_assessment`"],
        ["`04-modernization-plan/`", "Plan, tasks and CVE reports"],
    ]
    right = [
        ["`05-freeze.json`", "Freeze and the human Go"],
        ["`05-backup.json`", "File sizes, sha256, LSNs and row counts"],
        ["`05-restore.json`", "DMS offline result"],
        ["`05-cutover.json`", "Website identity and health after cutover"],
        ["`06-validation.md`", "Validation report and sign-off status"],
        ["`chain.json`", "What each step read and wrote, by sha256"],
    ]
    return f"""
<section class="page">
  <div class="eyebrow">Reproducibility and evidence</div>
  <h1 class="h-page">Play it again, and check every number</h1>
  {figure(shot, "Figure 5. The local cockpit during the run: the six steps, the live architecture and the Live CLI panel.").replace('class="fig"', 'class="fig shot narrow"')}
  <p>One command rewinds the demo in about 2 minutes, without redeploying Azure resources: `./scripts/demo.ps1 -Phase Reset`.</p>
  {table(["Reset puts back", "Reset keeps"], reset, cls="dense wrapcode")}
  <p>That is also the rollback. The cutover runbook sets a decision deadline 30 minutes into the window, and the old server stays stopped but intact for 30 days after a successful cutover. The rehearsal on 4 December rolled back at 11:56 and the old website answered again.</p>
  <h3 class="cap" style="margin-top:3mm">Where every number comes from, in `artifacts/`</h3>
  {table(["File", "What it holds"], left + right, cls="dense")}
  <div class="docfoot" style="margin-top:1mm;padding-top:1.6mm">Regenerate this PDF with `python cockpit/tools/build-report-pdf.py`.</div>
</section>"""


def build_html():
    builders = [page_summary, page_situation, page_tools, page_overview, page_step1, page_step2, page_step3, page_step4, page_step5a, page_step5b, page_step6, page_result, page_replay]
    # Page numbers follow the order of the sections (the build warns if one overflows).
    toc = [("2", "Executive summary"), ("3", "The starting point"), ("4", "Why three tools"), ("5 to 12", "The six steps"), ("13", "The result"), ("14", "Reproducibility and evidence")]
    pages = [page_cover(toc)] + [b() for b in builders]
    body = "".join(markup(p) for p in pages)
    return f'<!DOCTYPE html><html lang="en"><head><meta charset="utf-8"><title>{esc(TITLE)}</title><style>{CSS}</style></head><body>{body}</body></html>', len(pages)


def horizontal_overflow(browser, html_str):
    """Elements wider than the 176 mm text column. One of them makes Chromium shrink page 1 of the PDF."""
    page = browser.new_page(viewport={"width": 665, "height": 960})
    page.emulate_media(media="print")
    page.set_content(html_str, wait_until="load")
    found = page.evaluate(
        """() => [...document.querySelectorAll('.page *')]
            .filter((e) => e.getBoundingClientRect().right > 666 && !(e instanceof SVGElement))
            .map((e) => e.tagName.toLowerCase() + '.' + (e.className || '') + ' ' + (e.textContent || '').trim().slice(0, 40))
            .slice(0, 8)"""
    )
    page.close()
    return found


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--preview", help="folder for one PNG per page (needs PyMuPDF)")
    args = ap.parse_args()

    checked, problems, skipped = check_snapshot()
    for s in skipped:
        print(f"snapshot check skipped for {s}")
    print(f"snapshot check: {checked} facts compared with the artifacts, {len(problems)} differences")
    for p in problems:
        print(f"  DIFFERENCE {p}")
    if problems:
        sys.exit("The report no longer matches the artifacts: update RUN in build-report-pdf.py or restore the run.")

    html_str, expected = build_html()
    OUT_PDF.parent.mkdir(parents=True, exist_ok=True)
    with sync_playwright() as p:
        browser = p.chromium.launch(channel="msedge", headless=True)
        wide = horizontal_overflow(browser, html_str)
        if wide:
            browser.close()
            sys.exit("Content wider than the page column (it would shrink the cover):\n  " + "\n  ".join(wide))
        page = browser.new_page()
        page.set_content(html_str, wait_until="load")
        page.evaluate("document.fonts.ready")
        page.pdf(path=str(OUT_PDF), prefer_css_page_size=True, print_background=True, tagged=True, outline=True)
        browser.close()

    pages = None
    try:
        import fitz  # PyMuPDF, optional
        pages = len(fitz.open(OUT_PDF))
    except ImportError:
        fitz = None
        try:
            from pypdf import PdfReader  # optional
            pages = len(PdfReader(str(OUT_PDF)).pages)
        except ImportError:
            print("page count not checked: install PyMuPDF or pypdf")
    print(f"PDF written: {OUT_PDF} ({OUT_PDF.stat().st_size / 1024:.0f} KB, {pages if pages else '?'} pages, {expected} sections)")
    if args.preview and fitz:
        out = pathlib.Path(args.preview)
        out.mkdir(parents=True, exist_ok=True)
        for i, pg in enumerate(fitz.open(OUT_PDF), start=1):
            pg.get_pixmap(dpi=110).save(out / f"p{i:02d}.png")
        print(f"previews in {out}")
    if pages and pages != expected:
        sys.exit("A section overflowed onto an extra page. Shorten it or split it.")


if __name__ == "__main__":
    main()
