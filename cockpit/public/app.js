'use strict';

// Cockpit page: reads /api/status every 5 seconds and draws the journey, the map of the environment,
// the prerequisite register and the migration run. It keeps itself up to date: see "Live refresh".
// No framework, no build step.

const NS = 'http://www.w3.org/2000/svg';
const present = new URLSearchParams(location.search).get('mode') === 'present';
if (present) {
  document.body.classList.add('present');
  const link = document.getElementById('mode-link');
  link.textContent = 'Rehearsal mode';
  link.href = location.pathname;
}

const $ = (id) => document.getElementById(id);
const el = (tag, cls, text) => {
  const node = document.createElement(tag);
  if (cls) node.className = cls;
  if (text !== undefined && text !== null) node.textContent = text;
  return node;
};
const icon = (name, cls = 'icon') => {
  const svg = document.createElementNS(NS, 'svg');
  svg.setAttribute('class', cls);
  svg.setAttribute('aria-hidden', 'true');
  const use = document.createElementNS(NS, 'use');
  use.setAttribute('href', `icons.svg#i-${name}`);
  svg.append(use);
  return svg;
};

const pad = (n) => String(n).padStart(2, '0');
const fmtClock = (iso) => { const d = new Date(iso); return `${pad(d.getHours())}:${pad(d.getMinutes())}:${pad(d.getSeconds())}`; };
const fmtTime = (iso) => {
  if (!iso) return 'never';
  const d = new Date(iso);
  const today = new Date().toDateString() === d.toDateString();
  return today ? fmtClock(iso) : `${d.toLocaleDateString('en-GB', { day: 'numeric', month: 'short' })} ${fmtClock(iso)}`;
};
const fmtDuration = (ms) => {
  const s = Math.max(0, Math.round(ms / 1000));
  if (s < 60) return `${s} s`;
  const m = Math.floor(s / 60);
  if (m < 60) return `${m} min ${pad(s % 60)} s`;
  return `${Math.floor(m / 60)} h ${pad(m % 60)} min`;
};
const fmtInt = (n) => Number(n).toLocaleString('en-US');

// What each step shows, and where to look. The state of each step comes from the Status phase.
const STEPS = {
  1: { icon: 'catalyst', tool: 't-catalyst', toolName: 'Azure Catalyst', open: ['open-catalyst'],
    what: 'The appliance inventories the customer server: SQL Server 2014, its 2 databases and the IIS website, with their performance. Catalyst then assesses them for Azure SQL: the readiness of each target and the issues it finds.',
    look: 'Catalyst, inventory and the Azure SQL assessment' },
  2: { icon: 'code', tool: 't-modernize', toolName: 'Modernize CLI', open: ['open-cli', 'open-skills'],
    what: 'The Modernize CLI analyses the code of the website as it runs on the old server (tag legacy-2014) and lists what must change to run on Azure. Its report is the input of steps 3 and 4. It does not go to Catalyst yet.',
    look: 'the code analysis in the results' },
  3: { icon: 'check', tool: 't-skills', toolName: 'SQL skills', open: ['open-cli', 'open-skills'],
    what: 'recommend-migration-path picks the target and method from Catalyst measurements, code findings, and customer answers. generate-migration-prerequisite-plan then lists each prerequisite, its owner, and the evidence required.',
    look: 'the skill results and the "Ready to migrate?" panel' },
  4: { icon: 'code', tool: 't-modernize', toolName: 'Modernize CLI', open: ['open-cli', 'open-pr', 'open-site'],
    what: 'Modernize CLI updates the website to sign in with its Azure managed identity instead of a SQL password, patches vulnerable packages, opens a pull request, and deploys to App Service.',
    look: 'the pull request, then the new website' },
  5: { icon: 'catalyst', tool: 't-catalyst', toolName: 'Azure Catalyst', open: ['open-cli', 'open-catalyst', 'open-site'],
    what: 'First the Go decision: re-run the prerequisite plan with verified evidence from Catalyst, the scripts, and Step 4. Then freeze IIS, take final backups, restore both databases with Azure DMS offline, and switch the website live.',
    look: 'the wave in Catalyst and the "Migration run" panel' },
  6: { icon: 'check', tool: 't-skills', toolName: 'SQL skills', open: ['open-cli', 'open-skills'],
    what: 'validate-post-migration-data compares tables and row counts on SQL Server 2014 and Azure SQL Managed Instance (collected from CONTOSO-SQL14 on the private network) for final wave sign-off.',
    look: 'the validation report in the results' },
};

const RUN_STEPS = [
  { key: 'freeze', label: 'Freeze', icon: 'freeze' },
  { key: 'backup', label: 'Backup', icon: 'backup' },
  { key: 'restore', label: 'Restore', icon: 'restore' },
  { key: 'cutover', label: 'Switch-over', icon: 'switch' },
  { key: 'validation', label: 'Check', icon: 'check' },
  { key: 'rollback', label: 'Rollback', icon: 'rollback' },
];

// The states of generate-migration-prerequisite-plan, as it writes them in its plan.
const TILE_STATES = {
  confirmed: { label: 'Confirmed', color: 'var(--success)' },
  not_applicable: { label: 'Not applicable', color: 'var(--text-4)' },
  reported: { label: 'Reported, not verified', color: 'var(--catalyst)' },
  unknown: { label: 'Not established yet', color: 'var(--warning)' },
  missing: { label: 'Missing', color: 'var(--danger)' },
};
const SETTLED = ['confirmed', 'not_applicable'];

// Short names of the prerequisites of generate-migration-prerequisite-plan (COM: every path, P23: SQL MI through
// DMS). The full text of the skill is shown under the name in the hover card.
const PREREQ_NAMES = {
  'COM-001': 'Source version, edition and OS', 'COM-002': 'Full inventory and blockers', 'COM-003': 'Target sized and in place',
  'COM-004': 'Least-privilege roles', 'COM-005': 'Network path tested end to end', 'COM-006': 'Encryption and keys',
  'COM-007': 'Performance baseline', 'COM-008': 'Downtime agreed', 'COM-009': 'Application connections and switch-over',
  'COM-010': 'Validation defined', 'COM-011': 'Rollback defined', 'COM-012': 'Owners and evidence register',
  'P23-001': 'SQL Managed Instance provisioned', 'P23-002': 'Compatibility assessment, no blocker', 'P23-003': 'Source and migration permissions',
  'P23-004': 'Backups: one per file, with checksum', 'P23-005': 'Self-hosted integration runtime', 'P23-006': 'DMS resource provider registered',
  'P23-007': 'TDE certificate moved first', 'P23-008': 'Outage counted from the start', 'P23-009': 'Integration runtime auto-update',
};
const EVIDENCE_TYPES = {
  compatibility_assessment: 'Catalyst Azure SQL assessment', instance_object_inventory: 'Catalyst & DBA instance inventory',
  code_analysis: 'Modernize CLI code analysis', application_switch_plan: 'Modernize CLI auth switch (step 4)',
  target_instance_state: 'Instance state', role_assignment_export: 'Role assignments', target_login_creation: 'Website login on SQL MI',
  connectivity_test: 'Connectivity test', source_permission_check: 'Source permission check', backup_header_check: 'Backup header check',
  change_rate_measure: 'Change rate measured', provider_registration: 'Provider registration', freeze_rehearsal: 'Freeze rehearsal',
  final_backup_set: 'Final backups', dry_run_restore: 'Restore rehearsal', application_switch_rehearsal: 'Switch-over rehearsal',
  data_validation_rehearsal: 'Data validation rehearsal', rollback_rehearsal: 'Rollback rehearsal', cutover_runbook: 'Cutover runbook',
};
let tileData = new Map();
let evidenceIndex = null;

const VERDICTS = {
  blocked: { label: 'Blocked', cls: 'v-blocked', icon: 'error' },
  ready_with_conditions: { label: 'Ready with conditions', cls: 'v-conditions', icon: 'warning' },
  ready: { label: 'Ready', cls: 'v-ready', icon: 'ok' },
  unknown_requires_assessment: { label: 'Waiting for the assessment', cls: 'v-conditions', icon: 'wait' },
};

let lastStatus = null;
let selectedStep = null;
// The diagram highlights a step only once the presenter picks it (click again to clear).
let focusPinned = false;
let journeyKey = '';

function openTarget(id) {
  const src = $(id);
  if (!src) return;
  if (src.tagName === 'A') { if (src.href) window.open(src.href, '_blank', 'noopener'); }
  else src.click();
}

function setLink(id, href) {
  const a = $(id);
  if (href) { a.href = href; a.removeAttribute('aria-disabled'); a.removeAttribute('tabindex'); }
  else { a.removeAttribute('href'); a.setAttribute('aria-disabled', 'true'); a.setAttribute('tabindex', '-1'); }
}

/* Journey */
function renderJourney(steps) {
  const current = steps.find((s) => s.state === 'current');
  if (!focusPinned || !selectedStep || !steps.some((s) => s.id === selectedStep)) {
    selectedStep = current ? current.id : (steps.length ? steps[steps.length - 1].id : null);
  }
  const links = [...document.querySelectorAll('.links [id]')].map((a) => a.getAttribute('aria-disabled')).join();
  const key = JSON.stringify(steps) + selectedStep + links;
  if (key === journeyKey) return;
  journeyKey = key;

  const track = $('track');
  track.replaceChildren();
  for (const s of steps) {
    const info = STEPS[s.id] || {};
    const state = s.state === 'done' ? 'is-done' : s.state === 'current' ? 'is-current' : 'is-next';
    const li = el('li', `stage ${info.tool || ''} ${state}${s.id === selectedStep ? ' is-selected' : ''}`);
    li.tabIndex = 0;
    li.setAttribute('aria-label', `Step ${s.id}, ${s.title}: ${s.state}. ${s.summary}`);
    const dot = el('span', 'dot');
    const badge = el('span', 'badge');
    badge.append(icon(s.state === 'done' ? 'ok' : 'wait'));
    dot.append(icon(info.icon || 'ok'), badge);
    const title = el('h3');
    title.append(el('span', 'num', `${s.id}.`), document.createTextNode(s.title));
    const chip = el('span', 'chip', info.toolName || s.tool);
    li.append(dot, title, chip, el('p', 'result', s.summary));
    li.addEventListener('click', () => {
      focusPinned = !(focusPinned && selectedStep === s.id);
      selectedStep = s.id;
      journeyKey = '';
      renderJourney(steps);
    });
    li.addEventListener('keydown', (e) => { if (e.key === 'Enter' || e.key === ' ') { e.preventDefault(); li.click(); } });
    track.append(li);
  }
  renderNow(steps.find((s) => s.id === selectedStep));
  focusStep(focusPinned ? selectedStep : null);
}

function renderNow(step) {
  const now = $('now');
  now.replaceChildren();
  if (!step) { now.hidden = true; return; }
  now.hidden = false;
  const info = STEPS[step.id] || {};
  now.className = `now ${info.tool || ''}`;
  const badge = el('span', 'now-icon');
  badge.append(icon(info.icon || 'ok'));
  const prefix = step.state === 'done' ? 'Done' : step.state === 'current' ? 'Now' : 'Next';
  const actions = el('div', 'now-actions');
  for (const id of info.open || []) {
    const src = $(id);
    if (!src) continue;
    const b = el('button', 'btn');
    b.type = 'button';
    b.append(...Array.from(src.childNodes).map((n) => n.cloneNode(true)));
    if (src.getAttribute('aria-disabled') === 'true') b.disabled = true;
    b.addEventListener('click', () => (id === 'open-skills' ? openResults(STEP_RESULT[step.id]) : id === 'open-cli' ? openCli(step.id) : openTarget(id)));
    actions.append(b);
  }
  now.append(badge, el('p', 'now-title', `${prefix}: step ${step.id}, ${step.title}`), actions,
    el('p', 'now-text', `${info.what || step.summary} Where to look: ${info.look || 'the cockpit'}.`));
}

/* Architecture: before, during (live), after */
const archSvgs = {};
let archView = 'during';
let spriteRoot = null;

async function initArchitecture() {
  try {
    const sprite = await (await fetch('azure-icons.svg')).text();
    // Not display:none: Edge and Chrome do not paint the gradients of a symbol kept in a hidden subtree,
    // and most Azure icons are gradients. A zero-size box keeps the sprite rendered but invisible.
    const holder = document.createElement('div');
    holder.setAttribute('aria-hidden', 'true');
    holder.style.cssText = 'position:absolute;width:0;height:0;overflow:hidden';
    holder.innerHTML = sprite;
    spriteRoot = holder.querySelector('svg');
    spriteRoot.removeAttribute('style');
    spriteRoot.setAttribute('width', '0');
    spriteRoot.setAttribute('height', '0');
    document.body.prepend(holder);
  } catch (e) { /* the diagrams still draw, without icons */ }
  for (const key of Object.keys(Architecture.DIAGRAMS)) archSvgs[key] = Architecture.draw(key);
  showArchitecture(archView);
}

function showArchitecture(view) {
  archView = view;
  for (const tab of document.querySelectorAll('.tab')) {
    const on = tab.dataset.view === view;
    tab.setAttribute('aria-selected', String(on));
    tab.tabIndex = on ? 0 : -1;
  }
  const isTools = view === 'tools';
  const isFlow = view === 'flow';
  const isButtons = view === 'buttons';
  const isReport = view === 'report';
  const isPanel = isTools || isFlow || isButtons || isReport;
  const figure = $('arch-figure');
  const legend = $('arch-legend');
  const tools = $('arch-tools');
  const flow = $('arch-flow');
  const buttons = $('arch-buttons');
  const report = $('arch-report');
  figure.hidden = isPanel;
  legend.hidden = isPanel;
  if (tools) tools.hidden = !isTools;
  if (flow) {
    flow.hidden = !isFlow;
    if (isFlow) {
      DataFlow.init(flow);
      DataFlow.update(lastStatus ? lastStatus.steps : []);
    }
  }
  if (buttons) buttons.hidden = !isButtons;
  if (report) report.hidden = !isReport;
  if (isReport) loadMigrationReport();
  if (isPanel) return;
  figure.setAttribute('aria-labelledby', `tab-${view}`);
  figure.replaceChildren(archSvgs[view]);
  const d = Architecture.DIAGRAMS[view];
  legend.replaceChildren();
  for (const item of d.legend) {
    const li = el('li');
    const kind = item.kind || Architecture.STEP_TOOL[item.step];
    li.append(el('span', `lg-badge ${kind}`, String(item.n)), el('span', '', item.text));
    if (item.step && d.live) {
      li.dataset.step = item.step;
      li.addEventListener('mouseenter', () => focusStep(item.step));
      li.addEventListener('mouseleave', () => focusStep(focusPinned ? selectedStep : null));
      li.addEventListener('click', () => { selectedStep = item.step; focusPinned = true; journeyKey = ''; if (lastStatus) renderJourney(lastStatus.steps || []); });
    }
    legend.append(li);
  }
  if (lastStatus) Architecture.update(archSvgs.during, lastStatus);
  focusStep(focusPinned ? selectedStep : null);
}

const REPORT_DOCS = {
  report: {
    md: '/report/migration-report.md',
    pdf: '/report/migration-report.pdf',
    pdfDownload: 'Contoso-SQL2014-Migration-Report.pdf',
    mdDownload: 'Contoso-SQL2014-Migration-Report.md',
    desc: 'Write-up of the 5 December 2026 live run: 8 min 47 s cutover, 12 min 45 s freeze to validated, 23,814 rows matched, all 6 steps and diagrams.',
    emptyHint: 'Report not available yet. Run python cockpit/tools/build-report-pdf.py to generate it.',
  },
  plan: {
    md: '/report/migration-plan.md',
    pdf: '/report/migration-plan.pdf',
    pdfDownload: 'Contoso-SQL2014-Global-Migration-Plan.pdf',
    mdDownload: 'Contoso-SQL2014-Global-Migration-Plan.md',
    desc: 'Microsoft Solutions Partner delivery blueprint (CONTOSO-AZMIG-2026): governance & RACI, recommendation, 4-week WBS & Gantt, 21 prerequisites, cutover runbook, RAID risks and rollback.',
    emptyHint: 'Migration plan not available yet. Run python cockpit/tools/build-plan-pdf.py to generate it.',
  },
};
let activeReportDoc = 'report';
let loadedReportDoc = null;
let reportScrollHandler = null;

async function loadMigrationReport(docKey = activeReportDoc) {
  const cfg = REPORT_DOCS[docKey] || REPORT_DOCS.report;
  activeReportDoc = docKey;
  for (const btn of document.querySelectorAll('.report-doc-btn')) {
    const on = btn.dataset.doc === docKey;
    btn.classList.toggle('is-active', on);
    btn.setAttribute('aria-selected', String(on));
  }
  const desc = $('report-bar-desc');
  if (desc) desc.textContent = cfg.desc;
  const dlPdf = $('report-dl-pdf');
  if (dlPdf) { dlPdf.href = cfg.pdf; dlPdf.download = cfg.pdfDownload; }
  const dlMd = $('report-dl-md');
  if (dlMd) { dlMd.href = cfg.md; dlMd.download = cfg.mdDownload; }
  const openPdf = $('report-open-pdf');
  if (openPdf) openPdf.href = cfg.pdf;

  if (loadedReportDoc === docKey) return;
  const body = $('report-body');
  if (!body) return;
  if (reportScrollHandler) { body.removeEventListener('scroll', reportScrollHandler); reportScrollHandler = null; }
  body.replaceChildren(el('p', 'hint', 'Loading document...'));
  try {
    const res = await fetch(cfg.md);
    if (!res.ok) throw new Error(`HTTP ${res.status}`);
    const md = (await res.text()).replace(/\r\n/g, '\n');
    if (window.marked) {
      body.innerHTML = marked.parse(md);
      polishReport(body);
    } else body.replaceChildren(el('pre', '', md));
    body.scrollTop = 0;
    loadedReportDoc = docKey;
  } catch (e) {
    body.replaceChildren(el('p', 'hint', cfg.emptyHint));
  }
}

for (const btn of document.querySelectorAll('.report-doc-btn')) {
  btn.addEventListener('click', () => loadMigrationReport(btn.dataset.doc));
}

// Step number to tool class (Step 5 is shared: SQL skills decide, then Catalyst and DMS migrate).
const REPORT_STEP_TOOL = { 1: 't-catalyst', 2: 't-modernize', 3: 't-skills', 4: 't-modernize', 5: 't-catalyst', 6: 't-skills' };
const REPORT_NAV = [
  [/^Summary/, 'Summary'], [/^The situation/, 'Situation'], [/^Why no single tool/, 'Why three tools'],
  [/^The six steps/, 'Overview'], [/^The result/, 'Result'], [/^Security/, 'Security'],
  [/^Play it again/, 'Replay'], [/^Where the evidence/, 'Evidence'],
  [/^Document control/i, 'Control'], [/^1\.\s*Executive/i, '1. Scope'],
  [/^2\.\s*Project governance/i, '2. Governance'], [/^3\.\s*Current state/i, '3. Architecture'],
  [/^4\.\s*Migration strategy/i, '4. Strategy'], [/^5\.\s*Work breakdown/i, '5. Gantt & WBS'],
  [/^6\.\s*Prerequisite/i, '6. Prerequisites'], [/^7\.\s*Technical execution/i, '7. Runbook'],
  [/^8\.\s*Risk register/i, '8. Risks & sign-off'],
];

// Turns the GitHub-flavoured Markdown of docs/report/migration-report.md into the report layout:
// callouts from > [!NOTE] alerts, step badges, figures with captions, diff colours, a section bar.
function polishReport(body) {
  const lead = (kind) => ({ note: 'Note', tip: 'Tip', important: 'Important', warning: 'Warning', caution: 'Caution' })[kind];

  for (const img of body.querySelectorAll('img[src^="../media/"]')) img.setAttribute('src', img.getAttribute('src').replace('../media/', '/media/'));
  for (const a of body.querySelectorAll('a[href^="../../artifacts/"]')) a.setAttribute('href', `/api/artifact?path=${encodeURIComponent(a.getAttribute('href').replace('../../', ''))}`);
  for (const a of body.querySelectorAll('a[href]')) { a.target = '_blank'; a.rel = 'noopener'; }

  for (const t of body.querySelectorAll('table')) {
    const wrap = el('div', 'table-wrap');
    t.replaceWith(wrap);
    wrap.append(t);
  }

  for (const bq of body.querySelectorAll('blockquote')) {
    const first = bq.firstElementChild;
    const m = first && /^\s*\[!(NOTE|TIP|IMPORTANT|WARNING|CAUTION)\]\s*/i.exec(first.textContent);
    if (!m) continue;
    const kind = m[1].toLowerCase();
    const marker = first.firstChild;
    marker.textContent = marker.textContent.replace(/^\s*\[![A-Z]+\]\s*/i, '');
    if (!marker.textContent) marker.remove();
    bq.classList.add('callout', `callout-${kind}`);
    bq.prepend(el('div', 'callout-title', lead(kind)));
  }

  for (const p of body.querySelectorAll(':scope > p')) {
    const only = p.children.length === 1 && p.firstElementChild.tagName === 'IMG' && !p.textContent.trim();
    if (!only) continue;
    p.classList.add(p.firstElementChild.getAttribute('src').endsWith('banner.jpg') ? 'report-banner' : 'figure');
    const cap = p.nextElementSibling;
    if (cap && cap.tagName === 'P' && cap.children.length === 1 && cap.firstElementChild.tagName === 'EM' && cap.textContent.trim() === cap.firstElementChild.textContent.trim()) cap.classList.add('figcaption');
  }

  for (const code of body.querySelectorAll('pre > code.language-diff')) {
    code.replaceChildren(...code.textContent.replace(/\n$/, '').split('\n').map((line) => el('span', line.startsWith('+') ? 'd-add' : line.startsWith('-') ? 'd-del' : 'd-ctx', line || ' ')));
  }

  const sections = [];
  for (const h of body.querySelectorAll('h2')) {
    h.id = `report-${sections.length}`;
    const step = /^Step (\d)[:.]\s*/.exec(h.textContent);
    let label = (REPORT_NAV.find(([re]) => re.test(h.textContent)) || [null, h.textContent])[1];
    if (step) {
      const text = h.firstChild;
      text.textContent = text.textContent.replace(/^Step \d[:.]\s*/, '');
      h.prepend(el('span', `step-badge ${REPORT_STEP_TOOL[step[1]]}`, `Step ${step[1]}`));
      label = `Step ${step[1]}`;
      const strip = h.nextElementSibling;
      if (strip && strip.classList.contains('table-wrap')) strip.classList.add('step-strip');
    }
    sections.push({ h, label, tool: step ? REPORT_STEP_TOOL[step[1]] : '' });
  }

  const nav = el('nav', 'report-nav');
  nav.setAttribute('aria-label', 'Report sections');
  for (const s of sections) {
    const a = el('a', `report-nav-link ${s.tool}`, s.label);
    a.href = `#${s.h.id}`;
    a.addEventListener('click', (e) => { e.preventDefault(); s.h.scrollIntoView({ behavior: 'smooth', block: 'start' }); });
    s.link = a;
    nav.append(a);
  }
  body.prepend(nav);
  const mark = () => {
    const top = body.scrollTop + nav.offsetHeight + 24;
    let current = null;
    for (const s of sections) if (s.h.offsetTop <= top) current = s;
    for (const s of sections) s.link.classList.toggle('is-current', s === current);
  };
  reportScrollHandler = mark;
  body.addEventListener('scroll', mark, { passive: true });
  mark();
}

function focusStep(step) {
  Architecture.focus(archSvgs.during, step);
  for (const li of document.querySelectorAll('.arch-legend li[data-step]')) li.classList.toggle('is-focus', Number(li.dataset.step) === step);
}

for (const tab of document.querySelectorAll('.tab')) {
  tab.addEventListener('click', () => showArchitecture(tab.dataset.view));
  tab.addEventListener('keydown', (e) => {
    const tabs = [...document.querySelectorAll('.tab')];
    const i = tabs.indexOf(tab);
    const next = e.key === 'ArrowRight' ? tabs[(i + 1) % tabs.length] : e.key === 'ArrowLeft' ? tabs[(i - 1 + tabs.length) % tabs.length] : null;
    if (next) { e.preventDefault(); next.focus(); showArchitecture(next.dataset.view); }
  });
}

// Used by cockpit/tools/export-diagrams.py to write docs/media/architecture-*.svg.
window.exportDiagrams = () => Object.fromEntries([...Object.keys(Architecture.DIAGRAMS), 'flow'].map((k) => [k, Architecture.exportSvg(k, spriteRoot)]));
/* Readiness */
function verdictPill(value) {
  const v = VERDICTS[value] || { label: value, cls: '', icon: 'wait' };
  const pill = el('span', `pill ${v.cls}`);
  pill.append(icon(v.icon), document.createTextNode(v.label));
  return pill;
}

// A plan that is not the current output of step 3 in the register of the chain belongs to an earlier chain.
const planFromRehearsal = (st) => Boolean((st.prerequisites || {}).verdict) && !((st.chain || {}).prerequisites);

function renderReadiness(st) {
  const p = st.prerequisites || {};
  const verdict = $('verdict');
  verdict.replaceChildren();
  const tiles = $('tiles');
  tiles.replaceChildren();
  const legend = $('tile-legend');
  legend.replaceChildren();
  if (!p.verdict || planFromRehearsal(st)) {
    verdict.append(el('span', 'hint', p.verdict
      ? 'No prerequisite plan for the current recommendation yet: run "2. Prerequisite plan" in step 3.'
      : 'No prerequisite plan yet: it comes with step 3.'));
    $('verdict-text').textContent = '';
    return;
  }

  verdict.append(verdictPill(p.verdict));
  if (p.verdictWithEvidence) verdict.append(icon('arrow', 'icon arrow'), verdictPill(p.verdictWithEvidence));

  const register = p.register || [];
  const counts = {};
  for (const r of register) {
    counts[r.state] = (counts[r.state] || 0) + 1;
    const t = el('div', `tile s-${r.state}`, r.id);
    t.setAttribute('role', 'listitem');
    t.tabIndex = 0;
    t.dataset.id = r.id;
    t.setAttribute('aria-label', `${r.id}, ${PREREQ_NAMES[r.id] || r.title}: ${(TILE_STATES[r.state] || {}).label || r.state}`);
    tiles.append(t);
  }
  tileData = new Map(register.map((r) => [r.id, r]));
  const settled = register.filter((r) => SETTLED.includes(r.state)).length;
  $('verdict-text').textContent = register.length
    ? `The skill counts ${settled} of ${register.length} prerequisites confirmed or not applicable.`
    : 'The plan lists no prerequisite.';

  for (const [state, def] of Object.entries(TILE_STATES)) {
    if (!counts[state]) continue;
    const li = el('li');
    const sw = el('span', 'swatch');
    sw.style.background = def.color;
    li.append(sw, document.createTextNode(`${def.label}: ${counts[state]}`));
    legend.append(li);
  }
  if (tipFor && !document.contains(tipFor)) hideTip();
}

/* Hover card of a prerequisite tile, at once on hover or keyboard focus: its short name, the text of the
   skill, its state, and the evidence that proves it or what is still expected. */
async function loadEvidenceIndex() {
  if (evidenceIndex) return evidenceIndex;
  try {
    const data = await (await fetch('/api/artifact?path=artifacts/03-evidence/evidence.json')).json();
    evidenceIndex = new Map((Array.isArray(data) ? data : data.evidence || []).map((e) => [e.id, e]));
  } catch (e) { evidenceIndex = new Map(); }
  return evidenceIndex;
}

const tip = el('div', 'tipcard');
tip.id = 'tipcard';
tip.setAttribute('role', 'tooltip');
tip.hidden = true;
document.body.append(tip);
let tipFor = null;

function placeTip(tile) {
  const r = tile.getBoundingClientRect();
  const w = tip.offsetWidth;
  const h = tip.offsetHeight;
  const left = Math.max(8, Math.min(r.left + r.width / 2 - w / 2, innerWidth - w - 8));
  const top = r.bottom + 8 + h > innerHeight - 8 ? r.top - h - 8 : r.bottom + 8;
  tip.style.left = `${left + scrollX}px`;
  tip.style.top = `${top + scrollY}px`;
}

async function showTip(tile) {
  const r = tileData.get(tile.dataset.id);
  if (!r) return;
  tipFor = tile;
  const index = await loadEvidenceIndex();
  if (tipFor !== tile) return;
  const state = TILE_STATES[r.state] || { label: r.state, color: 'var(--text-3)' };
  const head = el('div', 'tip-head');
  const st = el('span', 'tip-state', state.label);
  st.style.color = state.color;
  head.append(el('span', `tip-id s-${r.state}`, r.id), st);
  if (r.blocking && !SETTLED.includes(r.state)) head.append(el('span', 'tip-flag', 'Blocks the go decision'));
  tip.replaceChildren(head, el('p', 'tip-name', PREREQ_NAMES[r.id] || r.id), el('p', 'tip-text', r.title));
  if (r.owner) tip.append(el('p', 'tip-label', `Owner: ${r.owner}`));
  const ids = r.evidence || [];
  if (ids.length) {
    const ul = el('ul', 'tip-evidence');
    for (const id of ids) {
      const e = index.get(id);
      const li = el('li');
      li.append(el('strong', '', e ? `${id} ${EVIDENCE_TYPES[e.type] || e.type.replace(/_/g, ' ')}` : id));
      if (e && e.tool) li.append(el('span', '', e.tool));
      ul.append(li);
    }
    tip.append(el('p', 'tip-label', 'Evidence the skill accepted'), ul);
  }
  if (r.expected) tip.append(el('p', 'tip-label', 'Still expected'), el('p', 'tip-expected', r.expected));
  else if (r.state === 'not_applicable') tip.append(el('p', 'tip-expected', 'Not needed on this migration path.'));
  tip.hidden = false;
  tile.setAttribute('aria-describedby', 'tipcard');
  placeTip(tile);
}

function hideTip() {
  tip.hidden = true;
  if (tipFor) tipFor.removeAttribute('aria-describedby');
  tipFor = null;
}

$('tiles').addEventListener('pointerover', (e) => { const t = e.target.closest('.tile'); if (t && t !== tipFor) showTip(t); });
$('tiles').addEventListener('pointerleave', hideTip);
$('tiles').addEventListener('focusin', (e) => { const t = e.target.closest('.tile'); if (t) showTip(t); });
$('tiles').addEventListener('focusout', hideTip);
document.addEventListener('keydown', (e) => { if (e.key === 'Escape') hideTip(); });

/* Migration run */
function renderRun(st) {
  const list = $('run');
  list.replaceChildren();
  const run = st.run;
  const items = run ? Object.fromEntries(run.items.map((i) => [i.key, i])) : {};
  const steps = RUN_STEPS.filter((r) => !(r.key === 'rollback' && (!run || (run.source === 'current' && !(items.rollback && items.rollback.at)))));
  list.style.setProperty('--n', steps.length);
  // A rehearsal keeps its times but not the green: nothing has moved in this session yet.
  list.classList.toggle('is-rehearsal', Boolean(run && run.source !== 'current'));
  const start = items.freeze && items.freeze.at ? Date.parse(items.freeze.at) : null;
  for (const r of steps) {
    const it = items[r.key] || {};
    const done = Boolean(it.at);
    const li = el('li', `run-step ${done ? 'is-done' : 'is-next'}`);
    const ic = el('span', 'run-icon');
    ic.append(icon(r.icon));
    const label = r.key === 'restore' && it.by === 'Catalyst wave' ? 'Restore (wave)' : r.label;
    const time = done ? (start && r.key !== 'freeze' ? `${fmtClock(it.at)}\n+${fmtDuration(Date.parse(it.at) - start)}` : fmtClock(it.at)) : 'waiting';
    li.append(ic, el('span', 'run-label', label), el('span', 'run-time', time));
    list.append(li);
  }
  const check = items.validation && items.validation.at ? Date.parse(items.validation.at) : null;
  let hint = 'No run yet: the Catalyst wave, or the wave steps by script, fill this line.';
  if (run && run.source === 'current') hint = start ? `Live run, started at ${fmtClock(items.freeze.at)}` : 'Live run';
  else if (run) {
    const m = /^(\d{4})-(\d{2})-(\d{2})_(\d{2})(\d{2})$/.exec(run.name || '');
    const day = m ? new Date(Number(m[1]), Number(m[2]) - 1, Number(m[3])).toLocaleDateString('en-GB', { day: 'numeric', month: 'short' }) : '';
    const when = m ? `${day} at ${m[4]}:${m[5]}` : run.name;
    hint = `Last rehearsal, ${when}${start && check ? `: ${fmtDuration(check - start)} from the freeze to the check` : ''}`;
  }
  $('run-hint').textContent = hint;
  return hint;
}

// One line on each closed drawer, so the essentials show without opening it.
function renderDrawerHints(st, runHint) {
  const p = st.prerequisites || {};
  const register = p.register || [];
  const settled = register.filter((r) => SETTLED.includes(r.state)).length;
  const verdict = (VERDICTS[p.verdictWithEvidence || p.verdict] || {}).label;
  const parts = [];
  if (verdict && !planFromRehearsal(st)) parts.push(`Plan: ${verdict.toLowerCase()}`);
  else if (verdict) parts.push('No plan for the current recommendation yet');
  if (register.length && !planFromRehearsal(st)) parts.push(`${settled} of ${register.length} prerequisites settled`);
  const took = /: (.+) from the freeze/.exec(runHint || '');
  if (st.run) parts.push(st.run.source === 'current' ? 'live run in progress' : `last rehearsal${took ? `: ${took[1]}` : ''}`);
  $('drawer-hint').textContent = parts.join('  |  ');
  const failing = (st.checks || []).filter((c) => !c.ok).length;
  // Whether the demo is ready shows here only, at the bottom: the stage page stays about the demo itself.
  $('rehearsal-hint').textContent = failing ? `Not ready: ${failing} check${failing === 1 ? '' : 's'} to fix` : 'Ready for the demo';
}

/* Rehearsal */
function renderChecks(st) {
  const list = $('checks');
  list.replaceChildren();
  const checks = st.checks || [];
  // What still needs doing comes first; the checks that pass fold into one line.
  for (const c of checks.filter((x) => !x.ok)) {
    const li = el('li', 'ko');
    li.append(icon('warning'), el('span', 'name', c.name), el('span', 'detail', c.detail || ''));
    list.append(li);
  }
  const passing = checks.filter((x) => x.ok);
  if (passing.length) {
    const li = el('li', 'ok');
    li.append(icon('ok'), el('span', 'name', `${passing.length} checks pass`), el('span', 'detail', passing.map((x) => x.name).join(', ')));
    list.append(li);
  }
  $('deep-at').textContent = st.deepCheckAt
    ? `Last look inside the VMs: ${fmtTime(st.deepCheckAt)}`
    : 'No look inside the VMs yet: use Check.';
}

function render(st) {
  if (!st) return;
  lastStatus = st;
  setLink('open-catalyst', st.catalyst && st.catalyst.portalUrl);
  setLink('open-site', st.appService && st.appService.url);
  setLink('open-rg', st.azure && st.azure.portalRg);
  setLink('open-repo', st.github && st.github.repoUrl);
  const prs = (st.github && st.github.pullRequests) || [];
  const modernize = prs.find((p) => /modernize|azure/i.test(`${p.branch} ${p.title}`)) || prs[prs.length - 1];
  setLink('open-pr', modernize ? modernize.url : null);
  renderJourney(st.steps || []);
  DataFlow.update(st.steps || []);
  Architecture.update(archSvgs.during, st);
  renderReadiness(st);
  renderDrawerHints(st, renderRun(st));
  renderChecks(st);
}

function renderJob(job, refreshing) {
  const busy = Boolean(job && job.running);
  // Refresh runs beside the actions: it only waits for the refresh already under way.
  document.querySelectorAll('[data-phase]').forEach((b) => {
    b.disabled = b.dataset.phase === 'Status' && !b.dataset.deep ? Boolean(refreshing) : busy;
  });
  if (!job) return;
  const label = `${job.phase}${job.deep ? ' (look inside the VMs)' : ''}`;
  $('job-line').textContent = job.running
    ? `Running: ${label}, since ${fmtTime(job.startedAt)}`
    : `Last action: ${label}, ${job.exitCode === 0 ? 'succeeded' : `failed (code ${job.exitCode})`} at ${fmtTime(job.endedAt)}`;
}

/* Live refresh: the page asks for the state every 5 seconds (30 when the tab is hidden), redraws only when
   the state changed, keeps its age ticking, and reloads itself when its own code changes. */
let lastData = null;
let offline = false;
let renderedAt = null;
let pollTimer = null;
let pollRound = 0;
let pageVersion = null;
let artifactsVersion = null;
let reloadWanted = false;
let pendingScroll = 0;
let pendingCli = null;
const UI_KEY = 'cockpit-ui';

function fmtAge(seconds) {
  const s = Math.max(0, Math.round(seconds));
  if (s < 90) return `${s} s`;
  const m = Math.round(s / 60);
  return m < 60 ? `${m} min` : `${Math.floor(m / 60)} h ${pad(m % 60)} min`;
}

function renderLive() {
  const chip = $('fresh');
  const r = (lastData && lastData.refresh) || {};
  const st = lastData && lastData.status;
  // Age since the cockpit received this state; the Azure reads behind it started at generatedAt.
  const age = st ? (Date.now() - Date.parse(st.writtenAt || st.generatedAt)) / 1000 : null;
  const late = age === null || age > Math.max(2 * (r.everySeconds || 60) + 60, 180);
  let state;
  let text;
  if (offline) { state = 'is-offline'; text = 'Cockpit server unreachable, trying again'; }
  else if (r.running) { state = 'is-updating'; text = st ? `Updating now (state ${fmtAge(age)} old)` : 'Reading the state'; }
  else if (!st) { state = 'is-stale'; text = 'No state yet'; }
  else if (late) { state = 'is-stale'; text = `State is ${fmtAge(age)} old${r.ok === false ? ', the last update failed' : ''}`; }
  else { state = 'is-live'; text = `Live, updated ${fmtAge(age)} ago`; }
  chip.className = `fresh ${state}`;
  $('fresh-text').textContent = text;
  const lines = [r.idleSeconds === 0
    ? 'Background refresh turned off: use Refresh.'
    : `The page updates by itself. The cockpit reads Azure again every ${r.idleSeconds || 60} s, every ${r.busySeconds || 15} s during an action or a migration run, after each action and when a result changes.`];
  if (st) lines.push(`State read from Azure at ${fmtClock(st.generatedAt)}, received at ${fmtClock(st.writtenAt || st.generatedAt)}.`);
  if (r.startedAt && r.endedAt && !r.running) lines.push(`The last update took ${fmtDuration(Date.parse(r.endedAt) - Date.parse(r.startedAt))}.`);
  if (r.ok === false && r.error) lines.push(`The last update failed: ${r.error}`);
  if (r.nextAt && !r.running) lines.push(`Next one at ${fmtClock(r.nextAt)}.`);
  chip.title = lines.join('\n');
}

function checkVersions(v) {
  if (!v) return;
  if (pageVersion === null) pageVersion = v.page;
  else if (v.page !== pageVersion) { reloadWanted = true; reloadPage(); }
  if (artifactsVersion !== null && v.artifacts !== artifactsVersion) {
    evidenceIndex = null;
    if ($('viewer').open) updateResults();
  }
  artifactsVersion = v.artifacts;
}

function saveUi() {
  sessionStorage.setItem(UI_KEY, JSON.stringify({
    archView, selectedStep, focusPinned, y: Math.round(window.scrollY),
    cli: cli.open ? { tool: cli.tool, selected: cli.selected } : null,
    open: [...document.querySelectorAll('details.drawer[id]')].filter((d) => d.open).map((d) => d.id),
  }));
}

// New page code: reload, back on the same tab, drawers and scroll position. Never while a result is open.
function reloadPage() {
  if ($('viewer').open) return;
  saveUi();
  location.reload();
}

function restoreUi() {
  let ui = null;
  try { ui = JSON.parse(sessionStorage.getItem(UI_KEY) || 'null'); } catch (e) { /* ignored */ }
  sessionStorage.removeItem(UI_KEY);
  if (!ui) return;
  if (Architecture.DIAGRAMS[ui.archView] || ['tools', 'flow', 'buttons', 'report'].includes(ui.archView)) archView = ui.archView;
  selectedStep = ui.selectedStep ?? null;
  focusPinned = Boolean(ui.focusPinned);
  for (const id of ui.open || []) { const d = $(id); if (d) d.open = true; }
  pendingScroll = ui.y || 0;
  pendingCli = ui.cli || null;
}

async function refresh() {
  try {
    const ctl = new AbortController();
    const timer = setTimeout(() => ctl.abort(), 8000);
    const data = await (await fetch('/api/status', { signal: ctl.signal })).json();
    clearTimeout(timer);
    offline = false;
    lastData = data;
    const st = data.status;
    const renderKey = st ? `${st.generatedAt}|${st.localSig || ''}` : null;
    if (!st) { render(null); renderedAt = null; }
    else if (renderKey !== renderedAt) {
      render(st);
      renderedAt = renderKey;
      if (pendingScroll) { window.scrollTo(0, pendingScroll); pendingScroll = 0; }
    }
    renderJob(data.job, data.refresh && data.refresh.running);
    renderLive();
    checkVersions(data.versions);
    if (data.job && !present) {
      const job = await (await fetch('/api/job')).json();
      const log = $('log');
      log.hidden = !job || !job.lines || job.lines.length === 0;
      if (job && job.lines) {
        const atBottom = log.scrollTop + log.clientHeight >= log.scrollHeight - 8;
        log.textContent = job.lines.join('\n');
        if (atBottom) log.scrollTop = log.scrollHeight;
      }
    }
  } catch (e) {
    offline = true;
    renderedAt = null; // draw everything again once the server answers
    renderLive();
  }
}

async function poll() {
  const round = ++pollRound;
  clearTimeout(pollTimer);
  await refresh();
  if (round === pollRound) pollTimer = setTimeout(poll, document.hidden ? 30000 : 5000);
}

document.querySelectorAll('[data-phase]').forEach((button) => {
  button.addEventListener('click', async () => {
    const phase = button.dataset.phase;
    if (phase === 'Reset' && !confirm('Put the demo back in its starting state?')) return;
    if (phase === 'Freeze' && !confirm('Start the planned downtime? The old website shows a maintenance page.')) return;
    const qs = new URLSearchParams({ phase });
    if (button.dataset.deep) qs.set('deep', '1');
    const r = await fetch(`/api/run?${qs}`, { method: 'POST' });
    if (r.status === 409) alert('An action is already running.');
    poll();
  });
});

$('open-legacy').addEventListener('click', () => {
  alert('The old website is private, like at the customer.\n\nAzure portal > VM CONTOSO-SQL14 > Connect > Bastion,\nthen open http://localhost in the browser of the VM.');
});

/* Results window: centered 6-step track across the top (matching the main page) + sub-selection on the left. */
const RESULT_STEPS = [
  { id: 1, title: 'Discover', tool: 't-catalyst', icon: 'catalyst' },
  { id: 2, title: 'Read the code', tool: 't-modernize', icon: 'code' },
  { id: 3, title: 'Decide', tool: 't-skills', icon: 'check' },
  { id: 4, title: 'Adapt the code', tool: 't-modernize', icon: 'code' },
  { id: 5, title: 'Migrate', tool: 't-catalyst', icon: 'catalyst' },
  { id: 6, title: 'Check', tool: 't-skills', icon: 'check' },
];
const RESULT_NAMES = [
  [/^artifacts\/02-code-insights\/index\.md$/, 2, 'Summary report', 'Report'],
  [/^artifacts\/02-code-insights\/repos\/[^/]+\/report\.md$/, 2, 'ContosoOrders details', 'Report'],
  [/^artifacts\/03-input\/recommend-profile\.md$/, 3, 'Inputs (Catalyst, code, customer)', 'Input'],
  [/^artifacts\/03-recommendation\.md$/, 3, '1. Migration recommendation', 'Skill'],
  [/^artifacts\/03-prerequisite-plan\.md$/, 3, '2. Prerequisite plan', 'Skill'],
  [/^artifacts\/04-input\/plan-prompt\.txt$/, 4, 'Plan prompt (from step 3)', 'Input'],
  [/^artifacts\/04-modernization-plan\/plan\.md$/, 4, 'Modernization plan', 'Plan'],
  [/^artifacts\/04-input\/execute-prompt\.txt$/, 4, 'Execution prompt', 'Input'],
  [/^artifacts\/04-modernization-plan\/001[^/]*\/modernization-summary\.md$/, 4, 'Task 1: SQL MI Managed Identity', 'Task'],
  [/^artifacts\/04-modernization-plan\/002[^/]*\/modernization-summary\.md$/, 4, 'Task 2: Security summary', 'Task'],
  [/^artifacts\/04-modernization-plan\/002[^/]*\/cve-fix-summary\.md$/, 4, 'Task 2: CVE fixes', 'Task'],
  [/^artifacts\/03-evidence\/index\.md$/, 5, 'Evidence register', 'Evidence'],
  [/^artifacts\/03-prerequisite-plan-with-evidence\.md$/, 5, 'Go decision (plan with evidence)', 'Skill'],
  [/^artifacts\/06-validation\.md$/, 6, 'Post-migration validation', 'Skill'],
  [/^artifacts\/runs\/([^/]+)\/06-validation\.md$/, 6, (m) => `Post-migration validation (${runLabel(m[1])})`, 'Skill'],
];
// Which step of the chain wrote each output. The Results viewer keeps only the latest current output per step
// and drops out-of-date files and historical rehearsal runs.
const CHAIN_OUTPUTS = [
  [/^artifacts\/02-code-insights\//, 'assess'],
  [/^artifacts\/03-recommendation\.(md|json)$/, 'recommend'],
  [/^artifacts\/03-prerequisite-plan\.(md|json)$/, 'prerequisites'],
  [/^artifacts\/03-evidence\//, 'prerequisites-evidence'],
  [/^artifacts\/03-prerequisite-plan-with-evidence\.(md|json)$/, 'prerequisites-evidence'],
  [/^artifacts\/04-input\/plan-prompt\.txt$/, 'plan'],
  [/^artifacts\/04-modernization-plan\/(plan\.md|tasks\.json)$/, 'plan'],
  [/^artifacts\/04-input\/execute-prompt\.txt$/, 'execute'],
  [/^artifacts\/04-modernization-plan\/\d{3}[^/]*\//, 'execute'],
  [/^artifacts\/06-validation\.md$/, 'validate'],
];
function staleStep(path) {
  const hit = CHAIN_OUTPUTS.find(([re]) => re.test(path));
  const chain = (lastStatus || {}).chain;
  return hit && chain && chain[hit[1]] === false ? hit[1] : null;
}
function latestResultFiles(files) {
  const hasLiveValidation = files.includes('artifacts/06-validation.md');
  const latestRunValidation = hasLiveValidation
    ? null
    : files.filter((f) => /^artifacts\/runs\/[^/]+\/06-validation\.md$/.test(f)).sort().reverse()[0] || null;
  return files.filter((f) => {
    if (f === 'artifacts/chain.json') return false;
    if (f.startsWith('artifacts/runs/')) return f === latestRunValidation;
    if (staleStep(f)) return false;
    return true;
  });
}
const STEP_RESULT = { 2: 'artifacts/02-code-insights/index.md', 3: 'artifacts/03-recommendation.md', 4: 'artifacts/04-modernization-plan/plan.md', 5: 'artifacts/03-prerequisite-plan-with-evidence.md', 6: 'validation' };
let resultFiles = [];
let viewerStep = 3;

function runLabel(name) {
  const m = /^(\d{4})-(\d{2})-(\d{2})_(\d{2})(\d{2})$/.exec(name);
  return m ? `${new Date(+m[1], +m[2] - 1, +m[3]).toLocaleDateString('en-GB', { day: 'numeric', month: 'short' })}, ${m[4]}:${m[5]}` : name;
}

function stepForJson(path) {
  if (/^artifacts\/02-/.test(path)) return 2;
  if (/^artifacts\/03-(input|recommendation|prerequisite-plan\.)/.test(path)) return 3;
  if (/^artifacts\/04-/.test(path)) return 4;
  if (/^artifacts\/(03-evidence|03-prerequisite-plan-with-evidence|05-)/.test(path)) return 5;
  if (/^artifacts\/06-/.test(path)) return 6;
  return 5;
}

function describeResult(path) {
  for (const [i, [re, step, label, kind]] of RESULT_NAMES.entries()) {
    const m = re.exec(path);
    if (m) return { step, label: typeof label === 'function' ? label(m) : label, kind, raw: false, order: i };
  }
  const raw = path.endsWith('.json');
  const short = path.replace(/^artifacts\/(0\d-[^/]+\/)?/, '');
  return { step: stepForJson(path), label: short, kind: raw ? 'JSON' : 'File', raw, order: RESULT_NAMES.length };
}

const escapeHtml = (s) => s.replace(/[&<>"']/g, (c) => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[c]));
const safeHref = (h) => (/^(https?:\/\/|mailto:|\/|\.\.?\/|#)/i.test(String(h || '').trim()) ? h : '#');
// Raw HTML inside a result is shown as text, never run; disallow javascript:/data: links.
if (window.marked) {
  marked.use({
    gfm: true,
    renderer: {
      html(token) { return escapeHtml(token.raw || token.text || ''); },
      link(token) {
        const href = escapeHtml(safeHref(token.href));
        const title = token.title ? ` title="${escapeHtml(token.title)}"` : '';
        const text = this.parser.parseInline(token.tokens || []);
        return `<a href="${href}"${title}>${text}</a>`;
      },
    },
  });
}

function resolvePath(base, relative) {
  const parts = base.split('/').slice(0, -1);
  for (const seg of relative.split('/')) { if (seg === '..') parts.pop(); else if (seg && seg !== '.') parts.push(seg); }
  return parts.join('/');
}

let shownText = null;

// keepPlace: the same file again after a change on disk; redrawn only if it changed, at the same scroll position.
async function showResult(path, keepPlace = false) {
  const body = $('artifact-body');
  const text = await (await fetch(`/api/artifact?path=${encodeURIComponent(path)}`)).text();
  if (keepPlace && text === shownText && $('viewer-path').textContent === path) return;
  const top = body.scrollTop;
  shownText = text;
  const d = describeResult(path);
  if (d.step !== viewerStep) { viewerStep = d.step; buildResultsNav(); }
  $('viewer-title').textContent = d.label;
  $('viewer-path').textContent = path;
  for (const b of document.querySelectorAll('.nav-item')) {
    const current = b.dataset.path === path;
    b.setAttribute('aria-current', String(current));
    if (current && b.closest('details')) b.closest('details').open = true;
  }
  if (path.endsWith('.json')) {
    let pretty = text;
    try { pretty = JSON.stringify(JSON.parse(text), null, 2); } catch (e) { /* shown as is */ }
    body.replaceChildren(el('pre', 'json', pretty));
  } else if (path.endsWith('.md') && window.marked) {
    // The skills write their summary cards as several "> " lines; keep them as separate lines.
    body.innerHTML = marked.parse(text.replace(/\r\n/g, '\n').replace(/^(>[^\n]*\S)[ \t]*\n(?=>[ \t]*\S)/gm, '$1  \n'));
    for (const t of body.querySelectorAll('table')) { const wrap = el('div', 'table-wrap'); t.replaceWith(wrap); wrap.append(t); }
    for (const a of body.querySelectorAll('a[href]')) {
      const href = a.getAttribute('href');
      if (/^https?:\/\//i.test(href)) { a.target = '_blank'; a.rel = 'noopener'; continue; }
      const target = resolvePath(path, href.split('#')[0]);
      if (resultFiles.includes(target)) a.addEventListener('click', (e) => { e.preventDefault(); showResult(target); });
      else a.removeAttribute('href');
    }
  } else body.replaceChildren(el('pre', '', text));
  body.scrollTop = keepPlace ? top : 0;
}

function groupResultsByStep() {
  const byStep = new Map(RESULT_STEPS.map((s) => [s.id, { docs: [], raw: [] }]));
  for (const f of latestResultFiles(resultFiles)) {
    const d = describeResult(f);
    const bucket = byStep.get(d.step);
    if (!bucket) continue;
    (d.raw ? bucket.raw : bucket.docs).push({ path: f, ...d });
  }
  for (const bucket of byStep.values()) {
    bucket.docs.sort((a, b) => a.order - b.order || a.path.localeCompare(b.path));
    bucket.raw.sort((a, b) => a.path.localeCompare(b.path));
  }
  return byStep;
}

function buildResultsNav() {
  const byStep = groupResultsByStep();
  const bar = $('viewer-steps');
  bar.replaceChildren();
  const nav = $('viewer-nav');
  const rawOpen = Boolean(nav.querySelector('.nav-raw[open]'));
  const current = $('viewer-path').textContent;

  const activeBucket = byStep.get(viewerStep);
  if (!activeBucket || (!activeBucket.docs.length && !activeBucket.raw.length)) {
    const firstNonEmpty = RESULT_STEPS.find((s) => { const b = byStep.get(s.id); return b.docs.length || b.raw.length; });
    if (firstNonEmpty) viewerStep = firstNonEmpty.id;
  }

  for (const s of RESULT_STEPS) {
    const b = byStep.get(s.id);
    const count = b.docs.length;
    const total = count + b.raw.length;
    const hasFiles = total > 0;
    const selected = s.id === viewerStep && hasFiles;
    const btn = el('button', `vstage ${s.tool}${hasFiles ? '' : ' is-empty'}${selected ? ' is-selected' : ''}`);
    btn.type = 'button';
    btn.role = 'tab';
    btn.disabled = !hasFiles;
    btn.setAttribute('aria-selected', String(selected));
    const dot = el('span', 'vdot');
    dot.append(icon(s.icon));
    if (count) dot.append(el('span', 'vdot-count', String(count)));
    const label = el('span', 'vstage-label');
    label.append(el('span', 'num', `${s.id}.`), document.createTextNode(s.title));
    btn.append(dot, label);
    if (hasFiles) {
      btn.addEventListener('click', () => {
        viewerStep = s.id;
        buildResultsNav();
        const first = b.docs[0] || b.raw[0];
        if (first) showResult(first.path);
      });
    }
    bar.append(btn);
  }

  nav.replaceChildren();
  const stepDef = RESULT_STEPS.find((s) => s.id === viewerStep) || RESULT_STEPS[0];
  const bucket = byStep.get(stepDef.id) || { docs: [], raw: [] };
  nav.className = stepDef.tool;
  const head = el('div', 'viewer-nav-head');
  head.append(icon(stepDef.icon), el('span', '', `Step ${stepDef.id} · ${stepDef.title}`));
  nav.append(head);

  const makeItem = (it) => {
    const b = el('button', 'nav-item');
    b.type = 'button';
    b.dataset.path = it.path;
    b.title = it.path;
    b.setAttribute('aria-current', String(it.path === current));
    b.append(el('span', '', it.label));
    if (!it.raw && it.kind) b.append(el('span', 'nav-kind', it.kind));
    b.addEventListener('click', () => showResult(it.path));
    return b;
  };
  for (const it of bucket.docs) nav.append(makeItem(it));
  if (bucket.raw.length) {
    const details = el('details', 'nav-raw');
    if (rawOpen || (!bucket.docs.length)) details.open = true;
    details.append(el('summary', '', `Raw data (JSON), ${bucket.raw.length}`));
    for (const it of bucket.raw) details.append(makeItem(it));
    nav.append(details);
  }
}

function firstResult(preferred) {
  const visible = latestResultFiles(resultFiles);
  const latestValidation = ['artifacts/06-validation.md', ...visible.filter((f) => /runs\/[^/]+\/06-validation\.md$/.test(f)).sort().reverse()];
  const wanted = preferred === 'validation' ? latestValidation : [preferred];
  return [...wanted, 'artifacts/03-recommendation.md', 'artifacts/03-prerequisite-plan-with-evidence.md', 'artifacts/03-input/recommend-profile.md'].find((p) => p && visible.includes(p))
    || visible.find((f) => f.endsWith('.md'));
}

async function openResults(preferred) {
  resultFiles = await (await fetch('/api/artifacts')).json();
  const first = firstResult(preferred);
  if (first) viewerStep = describeResult(first).step;
  buildResultsNav();
  if (first) await showResult(first);
  else { $('viewer-title').textContent = 'No result yet'; $('artifact-body').replaceChildren(el('p', 'hint', 'The artifacts folder is empty.')); }
  if (!$('viewer').open) $('viewer').showModal();
}

// A result file changed while the window is open: new files join the list, the open one updates in place.
async function updateResults() {
  const current = $('viewer-path').textContent;
  resultFiles = await (await fetch('/api/artifacts')).json();
  const visible = latestResultFiles(resultFiles);
  buildResultsNav();
  if (visible.includes(current)) await showResult(current, true);
  else { const first = firstResult(); if (first) await showResult(first); }
}

$('open-skills').addEventListener('click', () => openResults());

/* Live CLI panel: runs the steps of config/cli-presets.json (the SQL skills in Copilot CLI, the Modernize CLI)
   through the cockpit server and shows the output as it comes. A recorded rehearsal can be replayed, faster,
   when a live run would be too long on stage. Follow-up questions carry on the same Copilot conversation. */
const cli = { open: false, tool: 'copilot', presets: [], selected: null, run: null, lineCount: 0, timer: null, edited: {}, canFollowUp: false, seq: 0 };
const cliPreset = (id) => cli.presets.find((p) => p.id === id);
const shorten = (s, n) => (s.length > n ? `${s.slice(0, n - 1)}…` : s);

async function openCli(step) {
  const seq = ++cli.seq;
  const data = await (await fetch('/api/cli')).json();
  if (seq !== cli.seq) return;
  cli.presets = data.presets || [];
  cli.canFollowUp = Boolean(data.canFollowUp);
  const wanted = step ? cli.presets.find((p) => p.step === step) : null;
  if (wanted) { cli.tool = wanted.tool; cli.selected = wanted.id; }
  if (!cliPreset(cli.selected) || cliPreset(cli.selected).tool !== cli.tool) cli.selected = (cli.presets.find((p) => p.tool === cli.tool) || {}).id;
  $('cli').hidden = false;
  document.body.classList.add('cli-open');
  cli.open = true;
  renderCliTabs();
  renderCliPresets();
  selectCliPreset(cli.selected);
  applyCliRun(data.run, true);
  scheduleCliPoll(700);
}

function closeCli() {
  saveCliEdit();
  $('cli').hidden = true;
  document.body.classList.remove('cli-open');
  cli.open = false;
  clearTimeout(cli.timer);
}

function renderCliTabs() {
  for (const t of document.querySelectorAll('.cli-tab')) {
    const on = t.dataset.tool === cli.tool;
    t.setAttribute('aria-selected', String(on));
    t.tabIndex = on ? 0 : -1;
  }
}

function renderCliPresets() {
  const box = $('cli-presets');
  box.replaceChildren();
  for (const p of cli.presets.filter((x) => x.tool === cli.tool)) {
    const b = el('button', 'cli-preset');
    b.type = 'button';
    b.setAttribute('role', 'listitem');
    b.dataset.id = p.id;
    b.setAttribute('aria-current', String(p.id === cli.selected));
    const tag = p.live === false ? 'Replay only' : p.hasReplay ? 'Rehearsal recorded' : '';
    b.append(el('span', 'step', `Step ${p.step}`), el('span', 'title', p.title), el('span', `tag${p.hasReplay ? ' recorded' : ''}`, tag), el('span', 'summary', p.summary || ''));
    b.addEventListener('click', () => selectCliPreset(p.id));
    box.append(b);
  }
}

function saveCliEdit() {
  const p = cliPreset(cli.selected);
  if (p && p.tool === 'copilot') cli.edited[p.id] = $('cli-text').value;
}

function selectCliPreset(id) {
  const p = cliPreset(id);
  if (!p) return;
  if (cli.selected !== id) saveCliEdit();
  cli.selected = id;
  for (const b of document.querySelectorAll('.cli-preset')) b.setAttribute('aria-current', String(b.dataset.id === id));
  const text = $('cli-text');
  text.readOnly = p.tool !== 'copilot';
  text.value = p.tool === 'copilot' ? (cli.edited[id] ?? p.prompt) : [p.before, p.command].filter(Boolean).join('\n');
  // "before" builds the input of the step from the outputs of the steps before it.
  $('cli-text-label').textContent = p.tool === 'copilot'
    ? `Prompt (you can edit it)${p.before ? `, run after ${p.before}, which builds its input` : ''}`
    : (p.before ? 'Commands: the first one builds the input from the steps before' : 'Command');
  updateCliButtons();
}

function cliLine(text) {
  const t = text.trim();
  const cls = /^●/.test(t) ? 'tool' : /^(Changes|AI Credits|Tokens|Resume)\b/.test(t) ? 'meta' : /^(ERROR|Error:|error:|Exception|throw)/.test(t) ? 'err' : '';
  return el('span', cls, `${text}\n`);
}

function applyCliRun(run, reset) {
  const out = $('cli-out');
  if (!run) { cli.run = null; renderCliStatus(); updateCliButtons(); return; }
  if (reset || !cli.run || run.id !== cli.run.id) {
    out.replaceChildren();
    const cmd = run.tool === 'copilot' ? `copilot${run.model ? ` --model ${run.model}` : ''} -p "${shorten(run.text.replace(/\s+/g, ' '), 220)}"${run.followUp ? ' --resume' : ''}` : run.text;
    out.append(el('span', 'cmd', `${run.mode === 'replay' ? 'Replay of the rehearsal\n' : ''}${run.before ? `> ${run.before}\n` : ''}> ${cmd}`));
    cli.lineCount = 0;
  }
  if (run.lines && run.lines.length) {
    const atBottom = out.scrollTop + out.clientHeight >= out.scrollHeight - 40;
    const frag = document.createDocumentFragment();
    for (const l of run.lines) frag.append(cliLine(l.text));
    out.append(frag);
    if (atBottom) out.scrollTop = out.scrollHeight;
  }
  cli.lineCount = run.lineCount ?? cli.lineCount;
  cli.run = run;
  renderCliStatus();
  updateCliButtons();
}

function renderCliStatus() {
  const s = $('cli-status');
  const r = cli.run;
  s.replaceChildren();
  if (!r) { s.className = 'cli-status'; s.append('Pick a step, then run it live or replay the rehearsal.'); return; }
  const p = cliPreset(r.presetId);
  const name = r.followUp ? 'follow-up question' : p ? p.title : r.presetId;
  const elapsed = (r.endedAt ? Date.parse(r.endedAt) : Date.now()) - Date.parse(r.startedAt);
  let cls = 'cli-status';
  let ic;
  let text;
  if (r.running) { cls += ' is-running'; ic = 'refresh'; text = r.mode === 'replay' ? `Replaying the rehearsal: ${name}` : `Running live, ${fmtDuration(elapsed)}: ${name}`; }
  else if (r.exitCode === 0) { cls += ' is-ok'; ic = 'ok'; text = r.mode === 'replay' ? `Rehearsal of ${fmtTime(r.recordedAt)}, ${fmtDuration(r.recordedMs)} live: ${name}` : `Done in ${fmtDuration(elapsed)}: ${name}`; }
  else if (r.stopped) { cls += ' is-ko'; ic = 'stop'; text = `Stopped: ${name}`; }
  else { cls += ' is-ko'; ic = 'error'; text = `Failed (code ${r.exitCode}): ${name}`; }
  s.className = cls;
  s.append(icon(ic), document.createTextNode(text));
}

function updateCliButtons() {
  const running = Boolean(cli.run && cli.run.running);
  const p = cliPreset(cli.selected);
  $('cli-stop').hidden = !running;
  $('cli-run').hidden = running;
  $('cli-run').disabled = !p || p.live === false;
  $('cli-run').title = p && p.live === false ? 'Too long for the stage: replay the rehearsal' : '';
  $('cli-replay').disabled = running || !p || !p.hasReplay;
  $('cli-replay').title = p && !p.hasReplay ? 'No recorded run yet: run it live once in a rehearsal' : '';
  $('cli-result').disabled = !p || !p.result;
  const done = Boolean(cli.run && !cli.run.running && cli.run.exitCode === 0 && p && cli.run.presetId === p.id);
  $('cli-result').classList.toggle('primary', done);
  $('cli-result').classList.toggle('subtle', !done);
  $('cli-follow').hidden = !p || p.tool !== 'copilot' || !cli.canFollowUp;
  $('cli-follow').querySelector('button').disabled = running;
  $('cli-clear').disabled = running || (!cli.run && !$('cli-out').hasChildNodes());
}

// Clear: an empty panel, and the next question starts a new Copilot conversation. Recorded rehearsals stay.
async function clearCli() {
  const r = await fetch('/api/cli/clear', { method: 'POST' });
  if (r.status === 409) { $('cli-status').className = 'cli-status is-ko'; $('cli-status').textContent = 'A run is in progress: stop it first.'; return; }
  cli.seq += 1;
  cli.run = null;
  cli.lineCount = 0;
  cli.canFollowUp = false;
  $('cli-out').replaceChildren();
  renderCliStatus();
  updateCliButtons();
  scheduleCliPoll(4000);
}

function scheduleCliPoll(ms) {
  clearTimeout(cli.timer);
  if (cli.open) cli.timer = setTimeout(pollCli, ms);
}

// Polls can overlap (a click asks for one at once): only the latest one is applied, so a late answer never puts
// an older run back on screen.
async function pollCli() {
  const seq = ++cli.seq;
  try {
    let data = await (await fetch(`/api/cli?from=${cli.lineCount}`)).json();
    if (seq !== cli.seq) return;
    if (data.run && cli.run && data.run.id !== cli.run.id) data = await (await fetch('/api/cli?from=0')).json();
    if (seq !== cli.seq) return;
    const wasRunning = Boolean(cli.run && cli.run.running);
    const recorded = (list) => list.map((p) => `${p.id}:${p.hasReplay}`).join();
    const presetsChanged = recorded(data.presets || []) !== recorded(cli.presets);
    cli.presets = data.presets || cli.presets;
    cli.canFollowUp = Boolean(data.canFollowUp);
    if (presetsChanged) { renderCliPresets(); selectCliPreset(cli.selected); }
    applyCliRun(data.run, Boolean(data.run && (!cli.run || data.run.id !== cli.run.id)));
    if (wasRunning && data.run && !data.run.running) {
      refresh();
      if ($('viewer').open) updateResults();
    }
  } catch (e) { /* the state poll already says when the cockpit server is away */ }
  if (seq === cli.seq) scheduleCliPoll(cli.run && cli.run.running ? 700 : 4000);
}

async function cliPost(action, body) {
  cli.seq += 1;
  const r = await fetch(`/api/cli/${action}`, { method: 'POST', headers: { 'Content-Type': 'application/json' }, body: JSON.stringify(body || {}) });
  const s = $('cli-status');
  if (r.status === 409) { s.className = 'cli-status is-ko'; s.textContent = 'Another run is in progress: stop it first.'; }
  else if (r.status === 404 && action === 'replay') { s.className = 'cli-status is-ko'; s.textContent = 'No recorded run for this step yet: run it live once in a rehearsal.'; }
  else if (r.status >= 400) { s.className = 'cli-status is-ko'; s.textContent = `The cockpit refused it (${r.status}).`; }
  scheduleCliPoll(150);
}

// Panel width: half the screen by default; drag its left edge, or use the arrow keys on it. Remembered.
const CLI_WIDTH_KEY = 'cockpit-cli-width';
function setCliWidth(px, save) {
  const w = Math.round(Math.max(480, Math.min(px, innerWidth - 420)));
  document.documentElement.style.setProperty('--cli-w', `${w}px`);
  if (save) localStorage.setItem(CLI_WIDTH_KEY, String(w));
}
if (Number(localStorage.getItem(CLI_WIDTH_KEY)) && innerWidth > 1100) setCliWidth(Number(localStorage.getItem(CLI_WIDTH_KEY)), false);
$('cli-resize').addEventListener('pointerdown', (e) => {
  const grip = e.currentTarget;
  grip.setPointerCapture(e.pointerId);
  document.body.classList.add('cli-resizing');
  const move = (ev) => setCliWidth(innerWidth - ev.clientX, false);
  const up = (ev) => {
    grip.removeEventListener('pointermove', move);
    grip.removeEventListener('pointerup', up);
    document.body.classList.remove('cli-resizing');
    setCliWidth(innerWidth - ev.clientX, true);
  };
  grip.addEventListener('pointermove', move);
  grip.addEventListener('pointerup', up);
});
$('cli-resize').addEventListener('keydown', (e) => {
  if (e.key !== 'ArrowLeft' && e.key !== 'ArrowRight') return;
  e.preventDefault();
  setCliWidth($('cli').getBoundingClientRect().width + (e.key === 'ArrowLeft' ? 40 : -40), true);
});
$('open-cli').addEventListener('click', () => (cli.open ? closeCli() : openCli()));
$('cli-close').addEventListener('click', closeCli);
for (const t of document.querySelectorAll('.cli-tab')) {
  t.addEventListener('click', () => {
    saveCliEdit();
    cli.tool = t.dataset.tool;
    renderCliTabs();
    renderCliPresets();
    selectCliPreset((cli.presets.find((p) => p.tool === cli.tool) || {}).id);
  });
}
$('cli-run').addEventListener('click', () => {
  saveCliEdit();
  const p = cliPreset(cli.selected);
  if (p) cliPost('run', { presetId: p.id, text: p.tool === 'copilot' ? $('cli-text').value : undefined });
});
$('cli-replay').addEventListener('click', () => { if (cli.selected) cliPost('replay', { presetId: cli.selected }); });
$('cli-stop').addEventListener('click', () => cliPost('stop'));
$('cli-clear').addEventListener('click', clearCli);
$('cli-result').addEventListener('click', () => { const p = cliPreset(cli.selected); if (p && p.result) openResults(p.result); });
$('cli-follow').addEventListener('submit', (e) => {
  e.preventDefault();
  const q = $('cli-follow-text').value.trim();
  const p = cliPreset(cli.selected);
  if (!q || !p) return;
  cliPost('run', { presetId: p.id, text: q, followUp: true });
  $('cli-follow-text').value = '';
});
$('viewer').addEventListener('close', () => { if (reloadWanted) reloadPage(); });
window.addEventListener('pagehide', saveUi);
document.addEventListener('visibilitychange', () => { if (!document.hidden) poll(); });
setInterval(() => { if (!document.hidden && lastData) renderLive(); }, 1000);

history.scrollRestoration = 'manual';
restoreUi();
initArchitecture().then(() => {
  poll();
  if (pendingCli) { cli.tool = pendingCli.tool; cli.selected = pendingCli.selected; openCli(); }
});
