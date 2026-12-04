'use strict';

// Cockpit page: reads /api/status every 5 seconds and draws the journey, the map of the environment,
// the prerequisite register and the migration run. No framework, no build step.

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
    what: 'The appliance inventories the customer server: SQL Server 2014, its 2 databases and the IIS website, with their performance.',
    look: 'Catalyst, inventory and assessments' },
  2: { icon: 'code', tool: 't-mixed', toolName: 'Catalyst + Modernize CLI', open: ['open-catalyst', 'open-skills'],
    what: 'The Modernize CLI analyses the website code and sends the result to Catalyst: what must change to run on Azure.',
    look: 'Catalyst, code insights' },
  3: { icon: 'sparkle', tool: 't-skills', toolName: 'SQL skills', open: ['open-skills'],
    what: 'The skills recommend SQL Managed Instance with an offline migration, then list every prerequisite, its owner and the evidence it needs.',
    look: 'the skill results, and the "Ready to migrate?" panel' },
  4: { icon: 'code', tool: 't-modernize', toolName: 'Modernize CLI', open: ['open-pr', 'open-site'],
    what: 'The Modernize CLI changes the website to sign in with its own Azure identity, with no password, opens a pull request, and deploys it to App Service.',
    look: 'the pull request, then the new website' },
  5: { icon: 'catalyst', tool: 't-catalyst', toolName: 'Azure Catalyst', open: ['open-catalyst', 'open-site'],
    what: 'The Catalyst wave runs: approval, freeze, final backup, migration of the databases to SQL Managed Instance, then the website switches over.',
    look: 'the wave in Catalyst, and the "Migration run" panel' },
  6: { icon: 'sparkle', tool: 't-skills', toolName: 'SQL skills', open: ['open-skills'],
    what: 'The validation skill compares the tables and the row counts of both sides. The wave then gets its last approval.',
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

const TILE_STATES = {
  proven: { label: 'Proven', color: 'var(--success)' },
  na: { label: 'Not applicable', color: 'var(--text-4)' },
  catalyst: { label: 'Waiting for Catalyst', color: 'var(--catalyst)' },
  signoff: { label: 'Waiting for a sign-off', color: 'var(--warning)' },
  open: { label: 'Open', color: 'var(--danger)' },
};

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
  if (!selectedStep || !steps.some((s) => s.id === selectedStep)) selectedStep = current ? current.id : (steps.length ? steps[steps.length - 1].id : null);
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
    b.addEventListener('click', () => openTarget(id));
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
    const holder = document.createElement('div');
    holder.hidden = true;
    holder.innerHTML = sprite;
    document.body.prepend(holder);
    spriteRoot = holder.querySelector('svg');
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
  const figure = $('arch-figure');
  figure.setAttribute('aria-labelledby', `tab-${view}`);
  figure.replaceChildren(archSvgs[view]);
  const d = Architecture.DIAGRAMS[view];
  const legend = $('arch-legend');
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

function renderReadiness(st) {
  const p = st.prerequisites || {};
  const verdict = $('verdict');
  verdict.replaceChildren();
  const tiles = $('tiles');
  tiles.replaceChildren();
  const legend = $('tile-legend');
  legend.replaceChildren();
  const expected = $('expected');
  expected.replaceChildren();
  if (!p.verdict) {
    verdict.append(el('span', 'hint', 'No prerequisite plan yet: it comes with step 3.'));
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
    const lines = [`${r.id}: ${r.title}`, (TILE_STATES[r.state] || {}).label];
    if (r.evidence && r.evidence.length) lines.push(`Evidence: ${r.evidence.join(', ')}`);
    if (r.expected) lines.push(`Still expected: ${r.expected}`);
    t.title = lines.filter(Boolean).join('\n');
    t.setAttribute('aria-label', lines.filter(Boolean).join('. '));
    tiles.append(t);
  }
  const settled = (counts.proven || 0) + (counts.na || 0);
  $('verdict-text').textContent = register.length
    ? `${settled} of ${register.length} prerequisites proven or not applicable.`
    : (p.evidence ? 'Evidence register ready: run the Evidence phase to draw it.' : 'No evidence yet: run Prepare.');

  for (const [state, def] of Object.entries(TILE_STATES)) {
    if (!counts[state]) continue;
    const li = el('li');
    const sw = el('span', 'swatch');
    sw.style.background = def.color;
    li.append(sw, document.createTextNode(`${def.label}: ${counts[state]}`));
    legend.append(li);
  }

  const groups = new Map();
  for (const r of register.filter((x) => ['catalyst', 'signoff', 'open'].includes(x.state))) {
    const k = r.expected || 'Evidence to collect';
    if (!groups.has(k)) groups.set(k, { state: r.state, ids: [] });
    groups.get(k).ids.push(r.id);
  }
  for (const [what, g] of groups) {
    const li = el('li');
    const ic = icon(g.state === 'catalyst' ? 'catalyst' : g.state === 'signoff' ? 'signoff' : 'warning');
    ic.style.color = (TILE_STATES[g.state] || {}).color;
    const body = el('div', '', what);
    body.append(el('span', 'who', g.ids.join(', ')));
    li.append(ic, body);
    expected.append(li);
  }
}

/* Migration run */
function renderRun(st) {
  const list = $('run');
  list.replaceChildren();
  const run = st.run;
  const items = run ? Object.fromEntries(run.items.map((i) => [i.key, i])) : {};
  const steps = RUN_STEPS.filter((r) => !(r.key === 'rollback' && run && run.source === 'current' && !(items.rollback && items.rollback.at)));
  list.style.setProperty('--n', steps.length);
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
  const settled = register.filter((r) => r.state === 'proven' || r.state === 'na').length;
  const verdict = (VERDICTS[p.verdictWithEvidence || p.verdict] || {}).label;
  const parts = [];
  if (verdict) parts.push(`Plan: ${verdict.toLowerCase()}`);
  if (register.length) parts.push(`${settled} of ${register.length} prerequisites settled`);
  const took = /: (.+) from the freeze/.exec(runHint || '');
  if (st.run) parts.push(st.run.source === 'current' ? 'live run in progress' : `last rehearsal${took ? `: ${took[1]}` : ''}`);
  $('drawer-hint').textContent = parts.join('  |  ');
  const failing = (st.checks || []).filter((c) => !c.ok).length;
  $('rehearsal-hint').textContent = failing ? `${failing} check${failing === 1 ? '' : 's'} to fix` : 'all checks pass';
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

function renderReady(st) {
  const ready = $('ready');
  const failing = (st.checks || []).filter((c) => !c.ok).length;
  ready.className = `ready ${st.ready ? 'is-ok' : 'is-ko'}`;
  $('ready-icon').setAttribute('href', `icons.svg#i-${st.ready ? 'ok' : 'warning'}`);
  $('ready-text').textContent = st.ready ? 'Ready for the demo' : `Not ready: ${failing} check${failing === 1 ? '' : 's'} to fix`;
  $('ready-why').textContent = st.ready ? '' : (st.checks || []).filter((c) => !c.ok).map((c) => c.name).join(', ');
  $('updated').textContent = `State from ${fmtTime(st.generatedAt)}, ${st.ageSeconds} s ago`;
}

function render(st) {
  if (!st) {
    $('ready').className = 'ready';
    $('ready-text').textContent = 'No state yet: use Check';
    return;
  }
  lastStatus = st;
  renderReady(st);
  setLink('open-catalyst', st.catalyst && st.catalyst.portalUrl);
  setLink('open-site', st.appService && st.appService.url);
  setLink('open-rg', st.azure && st.azure.portalRg);
  setLink('open-repo', st.github && st.github.repoUrl);
  const prs = (st.github && st.github.pullRequests) || [];
  const modernize = prs.find((p) => /modernize|azure/i.test(`${p.branch} ${p.title}`)) || prs[prs.length - 1];
  setLink('open-pr', modernize ? modernize.url : null);
  renderJourney(st.steps || []);
  Architecture.update(archSvgs.during, st);
  renderReadiness(st);
  renderDrawerHints(st, renderRun(st));
  renderChecks(st);
}

function renderJob(job) {
  const busy = Boolean(job && job.running);
  document.querySelectorAll('[data-phase]').forEach((b) => { b.disabled = busy; });
  if (!job) return;
  const label = `${job.phase}${job.deep ? ' (look inside the VMs)' : ''}`;
  $('job-line').textContent = job.running
    ? `Running: ${label}, since ${fmtTime(job.startedAt)}`
    : `Last action: ${label}, ${job.exitCode === 0 ? 'succeeded' : `failed (code ${job.exitCode})`} at ${fmtTime(job.endedAt)}`;
}

async function refresh() {
  try {
    const data = await (await fetch('/api/status')).json();
    render(data.status);
    renderJob(data.job);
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
    $('ready').className = 'ready is-ko';
    $('ready-text').textContent = 'Cockpit server unreachable';
  }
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
    refresh();
  });
});

$('open-legacy').addEventListener('click', () => {
  alert('The old website is private, like at the customer.\n\nAzure portal > VM CONTOSO-SQL14 > Connect > Bastion,\nthen open http://localhost in the browser of the VM.');
});

$('open-skills').addEventListener('click', async () => {
  const files = await (await fetch('/api/artifacts')).json();
  const select = $('artifact-list');
  select.replaceChildren(...files.map((f) => el('option', '', f)));
  const preferred = files.find((f) => /03-prerequisite-plan-with-evidence\.md$/.test(f)) || files.find((f) => /03-recommendation\.md$/.test(f));
  if (preferred) select.value = preferred;
  const show = async () => {
    $('artifact-body').textContent = select.value
      ? await (await fetch(`/api/artifact?path=${encodeURIComponent(select.value)}`)).text()
      : 'No result yet (the artifacts folder is empty).';
  };
  select.onchange = show;
  await show();
  $('viewer').showModal();
});

initArchitecture().then(refresh);
setInterval(refresh, 5000);
