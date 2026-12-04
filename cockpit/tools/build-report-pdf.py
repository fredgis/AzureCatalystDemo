"""Builds the styled Fluent 2 executive PDF report (docs/report/migration-report.pdf)
from the live artifacts and architecture SVGs of the Contoso SQL 2014 to Azure demo.

Uses the same Microsoft Fluent 2 palette, typography, tool colors, and vector architecture
diagrams as the cockpit web app, rendered to A4 PDF via Microsoft Edge (Playwright).

    python cockpit/tools/build-report-pdf.py
"""
import base64
import html
import json
import pathlib
from playwright.sync_api import sync_playwright

ROOT = pathlib.Path(__file__).resolve().parents[2]
MEDIA = ROOT / "docs" / "media"
ARTIFACTS = ROOT / "artifacts"
OUT_DIR = ROOT / "docs" / "report"
OUT_PDF = OUT_DIR / "migration-report.pdf"


def load_svg(name: str) -> str:
    return (MEDIA / name).read_text(encoding="utf-8")


def load_banner_uri() -> str:
    raw = (MEDIA / "banner.jpg").read_bytes()
    return "data:image/jpeg;base64," + base64.b64encode(raw).decode("ascii")


def load_json(rel: str):
    p = ARTIFACTS / rel
    if not p.exists():
        return None
    return json.loads(p.read_text(encoding="utf-8-sig"))


def build_prereq_tiles() -> tuple[str, dict]:
    plan = load_json("03-prerequisite-plan-with-evidence.json")
    counts = {"confirmed": 0, "not_applicable": 0, "unknown": 0, "missing": 0}
    tiles_html = []
    if plan and "prerequisites" in plan:
        for item in plan["prerequisites"]:
            st = item.get("status", "unknown")
            counts[st] = counts.get(st, 0) + 1
            cls = f"s-{st}"
            tiles_html.append(f'<div class="tile {cls}">{html.escape(item["id"])}</div>')
    return "".join(tiles_html), counts


def build_html() -> str:
    banner_uri = load_banner_uri()
    svg_flow = load_svg("architecture-flow.svg")
    svg_before = load_svg("architecture-before.svg")
    svg_during = load_svg("architecture-during.svg")
    svg_after = load_svg("architecture-after.svg")
    tiles_html, counts = build_prereq_tiles()
    settled = counts["confirmed"] + counts["not_applicable"]
    total_prereqs = sum(counts.values())

    return f"""<!DOCTYPE html>
<html lang="en">
<head>
<meta charset="utf-8">
<title>Contoso Orders: SQL Server 2014 to Azure Migration Report</title>
<style>
  @page {{
    size: A4;
    margin: 14mm 13mm 16mm 13mm;
  }}
  @page :first {{
    margin-top: 0;
  }}
  :root {{
    --font: "Segoe UI Variable Text", "Segoe UI", system-ui, sans-serif;
    --font-display: "Segoe UI Variable Display", "Segoe UI", system-ui, sans-serif;
    --mono: "Cascadia Mono", Consolas, monospace;
    --bg: #f5f5f5;
    --surface: #ffffff;
    --surface-2: #fafafa;
    --surface-3: #f0f0f0;
    --stroke: #e0e0e0;
    --stroke-strong: #d1d1d1;
    --text: #242424;
    --text-2: #424242;
    --text-3: #616161;
    --text-4: #707070;
    --brand: #0f6cbd;
    --brand-tint: #ebf3fc;
    --brand-stroke: #b4d6fa;
    --catalyst: #0f6cbd;
    --catalyst-tint: #ebf3fc;
    --modernize: #24292f;
    --modernize-tint: #eef0f2;
    --skills: #037579;
    --skills-tint: #e3f5f4;
    --success: #0e700e;
    --success-tint: #f1faf1;
    --success-stroke: #9fd89f;
    --warning: #bc4b09;
    --warning-tint: #fff9f5;
    --warning-stroke: #fdcfb4;
    --danger: #b10e1c;
    --danger-tint: #fdf3f4;
    --danger-stroke: #eeacb2;
  }}
  * {{ box-sizing: border-box; -webkit-print-color-adjust: exact; print-color-adjust: exact; }}
  body {{ margin: 0; font: 9.6pt/1.48 var(--font); color: var(--text); background: var(--surface); }}
  h1, h2, h3, h4 {{ font-family: var(--font-display); margin: 0; color: var(--text); }}
  p {{ margin: 0 0 8px; color: var(--text-2); }}
  code {{ font: 8.5pt/1.4 var(--mono); background: var(--surface-3); padding: 1px 4px; border-radius: 3px; color: var(--text); }}

  /* Cover Hero (Page 1) */
  .cover-banner {{
    margin: 0 -13mm 14px -13mm;
    background: linear-gradient(90deg, #f5f9fc 50%, #ddf1fb 50%);
    border-bottom: 2px solid var(--brand);
    padding: 0 13mm;
    text-align: center;
  }}
  .cover-banner img {{ display: block; width: 100%; max-width: 184mm; margin: 0 auto; height: auto; }}
  .cover-head {{ display: flex; justify-content: space-between; align-items: flex-start; gap: 12px; margin-bottom: 10px; }}
  .cover-head h1 {{ font-size: 19pt; line-height: 1.18; letter-spacing: -0.02em; }}
  .cover-sub {{ font-size: 10pt; color: var(--text-3); margin-top: 3px; }}
  .sample-badge {{
    flex: none; padding: 4px 10px; border-radius: 999px;
    background: var(--brand-tint); color: var(--brand); border: 1px solid var(--brand-stroke);
    font: 600 8.2pt var(--font); white-space: nowrap;
  }}
  .meta-strip {{
    display: grid; grid-template-columns: repeat(4, minmax(0, 1fr)); gap: 8px;
    padding: 9px 12px; margin-bottom: 12px;
    background: var(--surface-2); border: 1px solid var(--stroke); border-radius: 6px;
    font-size: 8.3pt;
  }}
  .meta-strip span {{ display: block; color: var(--text-3); font-size: 7.4pt; font-weight: 600; text-transform: uppercase; letter-spacing: .04em; }}
  .meta-strip strong {{ color: var(--text); font-weight: 600; }}

  .kpi-row {{ display: grid; grid-template-columns: repeat(4, minmax(0, 1fr)); gap: 9px; margin-bottom: 14px; }}
  .kpi {{
    padding: 10px 11px; border-radius: 7px; border: 1px solid var(--stroke); border-top: 3px solid var(--brand);
    background: var(--surface);
  }}
  .kpi.k-skills {{ border-top-color: var(--skills); }}
  .kpi.k-success {{ border-top-color: var(--success); }}
  .kpi.k-mod {{ border-top-color: var(--modernize); }}
  .kpi .k-val {{ font: 700 13.5pt/1.15 var(--font-display); color: var(--text); }}
  .kpi .k-lbl {{ font-size: 8pt; font-weight: 600; color: var(--text-3); margin-top: 3px; }}
  .kpi .k-sub {{ font-size: 7.6pt; color: var(--text-4); margin-top: 2px; }}

  /* Tool layers strip */
  .layers-3 {{ display: grid; grid-template-columns: repeat(3, minmax(0, 1fr)); gap: 9px; margin: 10px 0 12px; }}
  .layer-card {{
    padding: 10px 11px; border-radius: 7px; border: 1px solid var(--stroke); background: var(--surface-2);
    border-top: 3px solid var(--brand);
  }}
  .layer-card.l-mod {{ border-top-color: var(--modernize); }}
  .layer-card.l-skills {{ border-top-color: var(--skills); }}
  .layer-card h4 {{ font-size: 9.8pt; margin-bottom: 2px; }}
  .layer-card .l-role {{ font-size: 7.8pt; font-weight: 600; color: var(--brand); margin-bottom: 5px; display: block; }}
  .layer-card.l-mod .l-role {{ color: var(--modernize); }}
  .layer-card.l-skills .l-role {{ color: var(--skills); }}
  .layer-card p {{ font-size: 8.3pt; line-height: 1.4; margin: 0; }}

  /* Section styling */
  .section {{ margin-top: 14px; }}
  .page-break {{ page-break-before: always; break-before: page; }}
  .avoid-break {{ break-inside: avoid; page-break-inside: avoid; }}
  .sec-head {{
    display: flex; align-items: center; justify-content: space-between; gap: 10px;
    padding-bottom: 5px; margin-bottom: 10px; border-bottom: 1.5px solid var(--stroke);
  }}
  .sec-head h2 {{ font-size: 13pt; display: flex; align-items: center; gap: 8px; }}
  .step-num {{
    display: inline-grid; place-items: center; width: 22px; height: 22px; border-radius: 50%;
    font: 700 9.5pt var(--font-display); color: #ffffff; background: var(--brand);
  }}
  .step-num.t-mod {{ background: var(--modernize); }}
  .step-num.t-skills {{ background: var(--skills); }}

  .chip {{
    display: inline-flex; align-items: center; padding: 2px 8px; border-radius: 999px;
    font: 600 7.8pt var(--font); border: 1px solid transparent; white-space: nowrap;
  }}
  .chip.c-cat {{ background: var(--catalyst-tint); color: var(--catalyst); border-color: var(--brand-stroke); }}
  .chip.c-mod {{ background: var(--modernize-tint); color: var(--modernize); border-color: var(--stroke-strong); }}
  .chip.c-ski {{ background: var(--skills-tint); color: var(--skills); border-color: #a6d8d9; }}
  .pill {{
    display: inline-block; padding: 1.5px 7px; border-radius: 999px; font: 600 7.8pt var(--font);
    border: 1px solid var(--stroke); background: var(--surface-3); color: var(--text-2);
  }}
  .pill.p-ok {{ background: var(--success-tint); color: var(--success); border-color: var(--success-stroke); }}
  .pill.p-warn {{ background: var(--warning-tint); color: var(--warning); border-color: var(--warning-stroke); }}
  .pill.p-err {{ background: var(--danger-tint); color: var(--danger); border-color: var(--danger-stroke); }}

  /* Diagrams */
  .diagram-box {{
    border: 1px solid var(--stroke); border-radius: 7px; background: #ffffff;
    padding: 8px 10px; margin: 8px 0 12px; break-inside: avoid;
  }}
  .diagram-box .d-cap {{ font-size: 8.2pt; font-weight: 600; color: var(--text-3); margin-bottom: 6px; }}
  .diagram-box svg {{ display: block; width: 100%; height: auto; max-height: 82mm; }}
  .diagram-box.flow svg {{ max-height: 44mm; }}
  .diagram-box.tall svg {{ max-height: 98mm; }}

  /* Tables */
  table {{ width: 100%; border-collapse: collapse; margin: 6px 0 10px; font-size: 8.4pt; break-inside: avoid; }}
  th {{ background: var(--surface-3); text-align: left; font-weight: 600; color: var(--text); padding: 6px 8px; border-bottom: 1.5px solid var(--stroke-strong); }}
  td {{ padding: 5.5px 8px; border-bottom: 1px solid var(--stroke); vertical-align: top; color: var(--text-2); }}
  tr:nth-child(even) td {{ background: var(--surface-2); }}
  td.num, th.num {{ text-align: right; font-variant-numeric: tabular-nums; }}

  /* Callout */
  .callout {{
    padding: 9px 12px; border-left: 3.5px solid var(--brand); border-radius: 0 6px 6px 0;
    background: var(--brand-tint); margin: 8px 0 10px; font-size: 8.6pt; color: var(--text); break-inside: avoid;
  }}
  .callout.c-warn {{ border-left-color: var(--warning); background: var(--warning-tint); }}
  .callout.c-ok {{ border-left-color: var(--success); background: var(--success-tint); }}

  /* Prerequisite tiles (exact cockpit style) */
  .tiles {{ display: grid; grid-template-columns: repeat(7, minmax(0, 1fr)); gap: 5px; margin: 8px 0; }}
  .tile {{
    display: grid; place-items: center; height: 24px; border-radius: 4px;
    font: 600 7.6pt/1 var(--mono); border: 1px solid transparent;
  }}
  .tile.s-confirmed {{ background: var(--success-tint); color: var(--success); border-color: var(--success-stroke); }}
  .tile.s-not_applicable {{ background: transparent; color: var(--text-4); border: 1px dashed var(--stroke-strong); }}
  .tile.s-unknown {{ background: var(--warning-tint); color: var(--warning); border-color: var(--warning-stroke); }}
  .tile.s-missing {{ background: var(--danger-tint); color: var(--danger); border-color: var(--danger-stroke); }}
  .tile-legend {{ display: flex; gap: 14px; font-size: 8pt; color: var(--text-3); margin-bottom: 8px; }}
  .tile-legend b {{ color: var(--text); }}

  /* Run timeline (exact cockpit style) */
  .run-bar {{
    display: grid; grid-template-columns: repeat(5, minmax(0, 1fr)); gap: 6px;
    margin: 8px 0 12px; padding: 10px; border-radius: 7px;
    background: var(--surface-2); border: 1px solid var(--stroke); break-inside: avoid;
  }}
  .run-node {{ text-align: center; }}
  .run-node .rn-dot {{
    display: inline-grid; place-items: center; width: 26px; height: 26px; border-radius: 50%;
    background: var(--success-tint); color: var(--success); border: 1.5px solid var(--success-stroke);
    font: 700 8.5pt var(--font-display); margin-bottom: 4px;
  }}
  .run-node.is-warn .rn-dot {{ background: var(--warning-tint); color: var(--warning); border-color: var(--warning-stroke); }}
  .run-node .rn-lbl {{ font: 600 8.5pt var(--font-display); color: var(--text); }}
  .run-node .rn-time {{ font: 7.4pt/1.3 var(--mono); color: var(--text-3); }}

  .two-col {{ display: grid; grid-template-columns: repeat(2, minmax(0, 1fr)); gap: 10px; }}
  .box {{ padding: 10px 12px; border: 1px solid var(--stroke); border-radius: 7px; background: var(--surface-2); break-inside: avoid; }}
  .box h3 {{ font-size: 9.8pt; margin-bottom: 6px; }}
  .box ul {{ margin: 0; padding-left: 15px; font-size: 8.4pt; color: var(--text-2); display: grid; gap: 4px; }}
</style>
</head>
<body>

  <!-- PAGE 1: EXECUTIVE COVER & SUMMARY -->
  <div class="cover-banner">
    <img src="{banner_uri}" alt="Contoso SQL 2014 to Azure">
  </div>

  <div class="cover-head">
    <div>
      <h1>Contoso Orders: SQL Server 2014 to Azure Migration Report</h1>
      <p class="cover-sub">End-to-end execution report: Azure Catalyst, GitHub Copilot Modernize CLI, and Microsoft SQL Migration Skills</p>
    </div>
    <span class="sample-badge">Sample Project Report · 4 Dec 2026</span>
  </div>

  <div class="meta-strip">
    <div><span>Source</span><strong>CONTOSO-SQL14 (SQL 2014 Express)</strong></div>
    <div><span>Data Target</span><strong>SQL MI (fgicat-sqlmi-pl7gxq)</strong></div>
    <div><span>App Target</span><strong>App Service (fgicat-orders-pl7gxq)</strong></div>
    <div><span>Method &amp; Region</span><strong>Azure DMS Offline · Sweden Central</strong></div>
  </div>

  <div class="kpi-row">
    <div class="kpi">
      <div class="k-val">2 DBs · 12 MB</div>
      <div class="k-lbl">ContosoOrders &amp; Archive</div>
      <div class="k-sub">Both Online on SQL Managed Instance</div>
    </div>
    <div class="kpi k-success">
      <div class="k-val">2 min 13 s</div>
      <div class="k-lbl">Azure DMS Offline Restore</div>
      <div class="k-sub">Managed Identity, private keyless Blob</div>
    </div>
    <div class="kpi k-mod">
      <div class="k-val">0 Secrets · 2 CVEs</div>
      <div class="k-lbl">Code Modernized (PR #3)</div>
      <div class="k-sub">Entra Managed Identity + Pkcs 8.0.2</div>
    </div>
    <div class="kpi k-skills">
      <div class="k-val">{settled} / {total_prereqs} Settled</div>
      <div class="k-lbl">Prerequisite Plan (0 Missing)</div>
      <div class="k-sub">19/20 evidence records sha256 verified</div>
    </div>
  </div>

  <div class="callout">
    <strong>Executive Outcome:</strong> Contoso Orders moved from end-of-support SQL Server 2014 Express (IIS, plaintext SQL login) to passwordless Azure PaaS (Azure SQL Managed Instance + Azure App Service behind Microsoft Entra Easy Auth). Both Azure Catalyst and the SQL recommendation skill independently converged on <strong>Azure SQL Managed Instance via Azure DMS (offline)</strong> because the cross-database view between <code>ContosoOrders</code> and <code>ContosoArchive</code> blocks Azure SQL Database.
  </div>

  <div class="layers-3">
    <div class="layer-card">
      <h4>Azure Catalyst</h4>
      <span class="l-role">Portfolio &amp; Production · Steps 1 &amp; 5</span>
      <p>Inventories servers, SQL instances, databases and IIS without source code; assesses Azure SQL compatibility; orchestrates waves and Azure DMS offline.</p>
    </div>
    <div class="layer-card l-mod">
      <h4>Modernize CLI</h4>
      <span class="l-role">Application Source Code · Steps 2 &amp; 4</span>
      <p>Scans .NET Framework 4.7.2 source (<code>legacy-2014</code>), replaces <code>System.Data.SqlClient</code> and plaintext credentials with Entra Managed Identity, fixes CVEs, opens PR #3.</p>
    </div>
    <div class="layer-card l-skills">
      <h4>SQL Migration Skills</h4>
      <span class="l-role">Decision &amp; Governance · Steps 3, 5 Go &amp; 6</span>
      <p>Reconciles Catalyst findings, code insights, and customer answers to pick target and method, verifies sha256 prerequisite evidence, and validates post-migration data.</p>
    </div>
  </div>

  <div class="diagram-box flow">
    <div class="d-cap">End-to-End 6-Step Migration Flow</div>
    {svg_flow}
  </div>

  <!-- PAGE 2: ARCHITECTURE BEFORE / DURING / AFTER -->
  <div class="section page-break">
    <div class="sec-head">
      <h2>Architecture Evolution: Before, During, and After</h2>
      <span class="chip c-cat">Private Endpoints · Entra Only</span>
    </div>
    <p>Every data-plane component remains private with zero public SQL endpoints and zero shared storage keys. Network peering mirrors an enterprise ExpressRoute or site-to-site VPN.</p>

    <div class="diagram-box">
      <div class="d-cap">Before: Single On-Premises Server (SQL Server 2014 Express + IIS 10 + Plaintext SQL Login)</div>
      {svg_before}
    </div>

    <div class="diagram-box tall">
      <div class="d-cap">During the Migration: Catalyst Appliance, Modernize CLI, SQL Skills, Private Keyless Backup Storage, and Azure DMS Offline</div>
      {svg_during}
    </div>
  </div>

  <!-- PAGE 3: AFTER ARCHITECTURE + STEP 1 & STEP 2 -->
  <div class="section page-break">
    <div class="diagram-box">
      <div class="d-cap">After: Azure App Service (Entra Easy Auth) Connected via Managed Identity to Azure SQL Managed Instance</div>
      {svg_after}
    </div>

    <div class="sec-head" style="margin-top:14px">
      <h2><span class="step-num">1</span> Discovery and Assessment</h2>
      <span class="chip c-cat">Azure Catalyst</span>
    </div>
    <p>The Catalyst appliance (<code>CONTOSO-APPL</code>) inventoried <code>CONTOSO-SQL14</code> (Windows Server 2019 Datacenter, 2 cores, 3.9 GB RAM, 19 software packages, IIS 10.0, SQL Server 2014 SP3 Express build <code>12.3.6024.0</code>, 17 logins, 2 user databases). The Azure SQL assessment <code>contoso-orders-sql-sql</code> (sized <code>AsOnPremises</code>, confidence 100%) evaluated all three Azure SQL targets:</p>

    <table>
      <thead>
        <tr><th>Assessed Entity</th><th>Azure SQL Managed Instance</th><th>Azure SQL Database</th><th>SQL Server on Azure VM</th><th>Catalyst Strategy</th></tr>
      </thead>
      <tbody>
        <tr><td><strong>Instance <code>MSSQLSERVER</code></strong></td><td><span class="pill p-ok">Suitable</span> (TraceFlags warning)</td><td><span class="pill p-warn">ConditionallySuitable</span></td><td><span class="pill p-ok">Suitable</span></td><td>SQL MI (<code>PaaSPreferred</code>)</td></tr>
        <tr><td><strong>DB <code>ContosoArchive</code></strong> (6 MB)</td><td><span class="pill p-ok">Suitable</span></td><td><span class="pill p-warn">ConditionallySuitable</span> (<code>ServiceBroker</code>)</td><td><span class="pill p-ok">Suitable</span></td><td>SQL MI (<code>PaaSPreferred</code>)</td></tr>
        <tr><td><strong>DB <code>ContosoOrders</code></strong> (6 MB)</td><td><span class="pill p-ok">Suitable</span></td><td><span class="pill p-warn">ConditionallySuitable</span> (<code>CrossDatabaseReferences</code>, <code>ServiceBroker</code>)</td><td><span class="pill p-ok">Suitable</span></td><td>SQL MI (<code>PaaSPreferred</code>)</td></tr>
      </tbody>
    </table>
    <p>Catalyst Wave <code>Wave1-WavePlan_contoso-orders-sql_PaaSPreferred</code> reached <code>ReadyForExecution</code> with 4 entities ready, assigning <code>MSSQLSERVER</code> to <strong>SqlMI via AzureDatabaseMigrationService</strong>.</p>

    <div class="sec-head" style="margin-top:14px">
      <h2><span class="step-num t-mod">2</span> Application Code Insights</h2>
      <span class="chip c-mod">Modernize CLI</span>
    </div>
    <p>Ran on <code>fredgis/contoso-orders</code> at tag <code>legacy-2014</code> (<code>349b9cc</code>, 28 s, <code>claude-haiku-5.5</code>). Detected .NET Framework 4.7.2, C#, MSBuild, and 5 cloud-readiness findings:</p>
    <table>
      <thead>
        <tr><th>Rule / Finding</th><th>Severity</th><th class="num">Occurrences</th><th>Affected Code</th></tr>
      </thead>
      <tbody>
        <tr><td>SQL database connection detected</td><td><span class="pill p-warn">Potential</span></td><td class="num">1</td><td><code>ContosoOrders\\Web.config</code></td></tr>
        <tr><td>Local OS environment access detected</td><td><span class="pill p-warn">Potential</span></td><td class="num">1</td><td><code>ContosoOrders\\App_Code\\OrdersRepository.cs</code></td></tr>
        <tr><td><code>System.Data.SqlClient</code> dependency detected</td><td><span class="pill">Optional</span></td><td class="num">31</td><td><code>OrdersRepository.cs</code>, <code>Web.config</code></td></tr>
        <tr><td>Connection strings without configuration builders</td><td><span class="pill">Optional</span></td><td class="num">1</td><td><code>ContosoOrders\\Web.config</code></td></tr>
        <tr><td>Static content detected</td><td><span class="pill">Optional</span></td><td class="num">1</td><td><code>ContosoOrders\\ContosoOrders.csproj</code></td></tr>
      </tbody>
    </table>
    <div class="callout c-warn">
      <strong>Complementarity Insight:</strong> Inspecting source code alone, Modernize CLI defaulted to <strong>Azure SQL Database</strong> because it cannot see inside SQL Server. Step 3 reconciles Catalyst's cross-database finding with the code report to redirect Step 4 toward Azure SQL Managed Instance.
    </div>
  </div>

  <!-- PAGE 4: STEP 3 & STEP 4 -->
  <div class="section page-break">
    <div class="sec-head">
      <h2><span class="step-num t-skills">3</span> Target Decision and Prerequisite Plan</h2>
      <span class="chip c-ski">SQL Migration Skills</span>
    </div>
    <p><code>recommend-migration-path</code> (KB v3.15) combined Catalyst's discovery and Azure SQL assessment, Step 2's code analysis, and the customer/DBA interview answers (<code>ON_PREM</code>, <code>EOS_ESU</code>, <code>MANAGED_PAAS</code>, 1-hour Sunday <code>OFFLINE</code> window, RPO 0 / RTO 1 h, <code>SIMPLE</code> recovery, no TDE, <code>sysadmin</code> available, <code>azure-migrate</code> control plane).</p>

    <table>
      <thead>
        <tr><th>Decision Axis</th><th>Skill Output</th></tr>
      </thead>
      <tbody>
        <tr><td><strong>Primary target &amp; method</strong></td><td><strong>Azure SQL Managed Instance</strong> via <strong>Azure DMS (offline)</strong> · status <code>provisional</code> · control plane <code>azure-migrate</code></td></tr>
        <tr><td><strong>Tier</strong></td><td>General Purpose indicated by stated answers (uncertified until 7-day performance baseline is captured)</td></tr>
        <tr><td><strong>Alternative target</strong></td><td><strong>SQL Server on Azure VM</strong> (DMS offline, P25) if SQL login must stay or managed PaaS is relaxed</td></tr>
        <tr><td><strong>Targets ruled out</strong></td><td><strong>Azure SQL Database</strong> and <strong>SQL database in Fabric</strong> (<code>unsupported</code>: <code>CrossDatabaseReferences</code> + <code>ServiceBroker</code>)</td></tr>
        <tr><td><strong>Methods ruled out</strong></td><td><strong>MI Link</strong> (SQL 2014 &lt; 2016 and Express edition), <strong>Transactional replication</strong> (publisher &lt; 2016), <strong>LRS &amp; DMS online</strong> (SIMPLE recovery)</td></tr>
      </tbody>
    </table>

    <p>From that recommendation, <code>generate-migration-prerequisite-plan</code> produced the baseline P23 + COM checklist with initial verdict <span class="pill p-err">Blocked</span> (1 confirmed, 1 N/A, 1 missing <code>COM-009</code> for application authentication switch, 18 unknown).</p>

    <div class="sec-head" style="margin-top:16px">
      <h2><span class="step-num t-mod">4</span> Code Modernization and App Service Deployment</h2>
      <span class="chip c-mod">Modernize CLI</span>
    </div>
    <p><code>modernize plan create</code> and <code>plan execute</code> ran on a dedicated branch from <code>legacy-2014</code>, steered explicitly to <strong>Azure SQL Managed Instance + Microsoft Entra Managed Identity</strong> from Step 3's output:</p>

    <table>
      <thead>
        <tr><th>Plan Task</th><th>Status</th><th>Delivered Changes</th></tr>
      </thead>
      <tbody>
        <tr><td><code>001-transform-migration-sql-login-to-sqlmi-managed-identity</code></td><td><span class="pill p-ok">Success</span></td><td>Migrated to <code>Microsoft.Data.SqlClient 6.0.2</code> + <code>Azure.Identity</code> with <code>Authentication=Active Directory Managed Identity</code>; removed SQL login and password from <code>Web.config</code>; preserved <code>dbo.vCustomerHistory</code> three-part query and .NET Framework 4.7.2 / MVC 5; added binding redirects</td></tr>
        <tr><td><code>002-security-cve-remediation</code></td><td><span class="pill p-ok">Success</span></td><td>Scanned 41 packages; patched <code>System.Security.Cryptography.Pkcs</code> <code>8.0.1 -&gt; 8.0.2</code> resolving <strong>CVE-2026-84008</strong> (High) and <strong>CVE-2026-70162</strong> (Medium); 0 CVEs left</td></tr>
        <tr><td><code>003-deployment-appservice</code></td><td><span class="pill">Skipped</span></td><td>Published by <code>demo.ps1 -Phase Deploy</code> (MSBuild Release, 72 files, 5.1 MB) to pre-provisioned <code>fgicat-orders-pl7gxq</code> via Kudu Entra token</td></tr>
      </tbody>
    </table>

    <div class="two-col">
      <div class="box">
        <h3>Repository Hygiene (PR #3 Open)</h3>
        <ul>
          <li><code>fredgis/contoso-orders</code> branch <code>main</code> stays intact at tag <code>legacy-2014</code> (<code>349b9cc</code>) for repeatable demos.</li>
          <li>Modernized branch <code>modernize/to-azure</code> (<code>763e163c</code>) stays open in <strong>PR #3</strong> for live review without merging.</li>
        </ul>
      </div>
      <div class="box">
        <h3>App Service Easy Auth Fix</h3>
        <ul>
          <li>Entra Easy Auth populates <code>NameIdentifier</code> without the legacy ACS <code>identityprovider</code> claim.</li>
          <li>Added <code>AntiForgeryConfig.UniqueClaimTypeIdentifier = ClaimTypes.NameIdentifier</code> in <code>Global.cs</code>; verified live on <code>/</code> and <code>/Home/Health</code>.</li>
        </ul>
      </div>
    </div>
  </div>

  <!-- PAGE 5: STEP 5 (GO DECISION + DMS OFFLINE + CUTOVER) & STEP 6 (VALIDATION) -->
  <div class="section page-break">
    <div class="sec-head">
      <h2><span class="step-num">5</span> Go Decision, DMS Offline Restore, and Cutover</h2>
      <span class="chip c-cat">SQL Skills + Azure Catalyst / DMS</span>
    </div>
    <p><code>demo.ps1 -Phase Evidence</code> compiled <strong>20 evidence records (19 verified, 1 reported)</strong> with sha256 integrity hashes covering Catalyst SQL assessment, code insights, Prepare network/role tests, Step 4 managed-identity transformation, and rehearsals. Re-running <code>generate-migration-prerequisite-plan</code> moved the verdict from <span class="pill p-err">Blocked</span> to <span class="pill p-warn">Unknown / Assessment</span> with <strong>0 missing</strong> and <strong>{settled} of {total_prereqs} settled</strong>:</p>

    <div class="avoid-break">
      <div class="tiles">{tiles_html}</div>
      <div class="tile-legend">
        <span><b>Confirmed:</b> {counts["confirmed"]}</span>
        <span><b>Not applicable:</b> {counts["not_applicable"]}</span>
        <span><b>Not established yet (governance / 7-day baseline):</b> {counts["unknown"]}</span>
        <span><b>Missing:</b> {counts["missing"]}</span>
      </div>
    </div>

    <div class="run-bar">
      <div class="run-node"><div class="rn-dot">1</div><div class="rn-lbl">Freeze</div><div class="rn-time">21:28:20Z<br>0 SQL sessions</div></div>
      <div class="run-node"><div class="rn-dot">2</div><div class="rn-lbl">Backup</div><div class="rn-time">21:29:35Z<br>2 .bak checksum</div></div>
      <div class="run-node"><div class="rn-dot">3</div><div class="rn-lbl">Restore (DMS)</div><div class="rn-time">21:55:33Z<br>2 min 13 s · Online</div></div>
      <div class="run-node"><div class="rn-dot">4</div><div class="rn-lbl">Switch over</div><div class="rn-time">22:06:23Z<br>Live on SQL MI</div></div>
      <div class="run-node is-warn"><div class="rn-dot">5</div><div class="rn-lbl">Check (Skill)</div><div class="rn-time">22:21:14Z<br>+2 live orders</div></div>
    </div>

    <table>
      <thead>
        <tr><th>Database</th><th>Backup File &amp; Cutoff LSN</th><th>DMS Service &amp; Auth</th><th>SQL MI Status</th></tr>
      </thead>
      <tbody>
        <tr><td><code>ContosoOrders</code></td><td><code>ContosoOrders_full_20261204212935.bak</code> (LSN <code>69000000030400001</code>)</td><td><code>ContosoDMSDemo</code> · <code>ManagedIdentity</code></td><td><span class="pill p-ok">Online</span></td></tr>
        <tr><td><code>ContosoArchive</code></td><td><code>ContosoArchive_full_20261204212935.bak</code> (LSN <code>44000000007200001</code>)</td><td><code>ContosoDMSDemo</code> · <code>ManagedIdentity</code></td><td><span class="pill p-ok">Online</span></td></tr>
      </tbody>
    </table>

    <div class="sec-head" style="margin-top:14px">
      <h2><span class="step-num t-skills">6</span> Post-Migration Data Validation</h2>
      <span class="chip c-ski">validate-post-migration-data</span>
    </div>
    <p>Executed in <code>RowCount</code> profile (quiesced comparison) from inside <code>CONTOSO-SQL14</code> over the private network (Windows auth on SQL 2014, Microsoft Entra token on SQL MI) at <code>2026-12-04T22:21:14Z</code>:</p>

    <table>
      <thead>
        <tr><th>Database</th><th>Table</th><th class="num">SQL 2014 (Frozen)</th><th class="num">SQL MI</th><th class="num">Delta</th><th>Verdict</th></tr>
      </thead>
      <tbody>
        <tr><td><code>ContosoOrders</code></td><td><code>dbo.Customers</code></td><td class="num">200</td><td class="num">200</td><td class="num">0</td><td><span class="pill p-ok">Pass</span></td></tr>
        <tr><td><code>ContosoOrders</code></td><td><code>dbo.Products</code></td><td class="num">40</td><td class="num">40</td><td class="num">0</td><td><span class="pill p-ok">Pass</span></td></tr>
        <tr><td><code>ContosoOrders</code></td><td><code>dbo.Orders</code></td><td class="num">5,243</td><td class="num">5,245</td><td class="num">+2</td><td><span class="pill p-err">Fail</span></td></tr>
        <tr><td><code>ContosoOrders</code></td><td><code>dbo.OrderLines</code></td><td class="num">10,243</td><td class="num">10,245</td><td class="num">+2</td><td><span class="pill p-err">Fail</span></td></tr>
        <tr><td><code>ContosoArchive</code></td><td><code>dbo.ArchivedOrders</code></td><td class="num">8,000</td><td class="num">8,000</td><td class="num">0</td><td><span class="pill p-ok">Pass</span></td></tr>
      </tbody>
    </table>

    <div class="callout c-ok">
      <strong>Key Takeaway from Step 6:</strong> All 5 user tables migrated cleanly with zero missing or extra objects, and read-only <code>ContosoArchive</code> matched <code>8,000 = 8,000</code>. The exact <code>+2</code> rows in <code>Orders</code> and <code>OrderLines</code> came from 2 live orders created on the new App Service website after cutover (<code>22:06:23Z</code>) and before the snapshot (<code>22:21:14Z</code>). In production cutovers, run Step 6 validation before opening write traffic, or record an approved exception for post-cutover writes.
    </div>

    <div class="two-col" style="margin-top:8px">
      <div class="box">
        <h3>Security Posture Achieved</h3>
        <ul>
          <li>Private endpoints only on SQL MI and backup storage (<code>publicNetworkAccess: Disabled</code>).</li>
          <li>Keyless storage (<code>allowSharedKeyAccess: false</code>); no SAS tokens or SQL passwords anywhere.</li>
          <li>Entra-only SQL MI + App Service Managed Identity + Entra Easy Auth on the website.</li>
        </ul>
      </div>
      <div class="box">
        <h3>Sign-Off &amp; Replayability</h3>
        <ul>
          <li>Wave sign-off awaits approval of the <code>+2</code> post-cutover order exception (or pre-write re-check).</li>
          <li><code>demo.ps1 -Phase Reset</code> cleanly rewinds SQL MI, DMS tracking, IIS, and App Service for the next live demo.</li>
        </ul>
      </div>
    </div>
  </div>

</body>
</html>
"""


def main():
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    html_str = build_html()
    tmp_html = OUT_DIR / "_report_print.html"
    tmp_html.write_text(html_str, encoding="utf-8")
    try:
        with sync_playwright() as p:
            browser = p.chromium.launch(channel="msedge", headless=True)
            page = browser.new_page(viewport={"width": 1240, "height": 1754})
            page.goto(tmp_html.resolve().as_uri(), wait_until="networkidle")
            page.wait_for_timeout(400)
            page.pdf(
                path=str(OUT_PDF),
                format="A4",
                print_background=True,
                display_header_footer=True,
                header_template='<div style="font-size:7.5pt;color:#707070;width:100%;padding:0 13mm;display:flex;justify-content:space-between;font-family:Segoe UI,sans-serif;"><span>Contoso Orders · SQL Server 2014 to Azure Migration Report</span><span>Azure Catalyst · Modernize CLI · SQL Skills</span></div>',
                footer_template='<div style="font-size:7.5pt;color:#707070;width:100%;padding:0 13mm;display:flex;justify-content:space-between;font-family:Segoe UI,sans-serif;"><span>Sample Project Report (4 December 2026 live run)</span><span>Page <span class="pageNumber"></span> of <span class="totalPages"></span></span></div>',
                margin={"top": "14mm", "bottom": "16mm", "left": "13mm", "right": "13mm"},
            )
            browser.close()
    finally:
        tmp_html.unlink(missing_ok=True)
    print(f"PDF written: {OUT_PDF} ({OUT_PDF.stat().st_size / 1024:.1f} KB)")


if __name__ == "__main__":
    main()
