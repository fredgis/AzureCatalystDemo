'use strict';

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
  if (text !== undefined) node.textContent = text;
  return node;
};
const toolClass = (tool) => {
  if (/skill/i.test(tool)) return 'skills';
  if (/Catalyst/.test(tool) && /Modernize/.test(tool)) return 'mixed';
  if (/Modernize/.test(tool)) return 'modernize';
  return 'catalyst';
};
const stateClass = { done: 'is-done', current: 'is-current', next: 'is-todo' };
const fmtTime = (iso) => (iso ? new Date(iso).toLocaleString('en-GB', { dateStyle: 'short', timeStyle: 'medium' }) : '—');

function setLink(id, href) {
  const a = $(id);
  if (href) { a.href = href; a.removeAttribute('aria-disabled'); }
  else { a.removeAttribute('href'); a.setAttribute('aria-disabled', 'true'); }
}

function renderSteps(steps) {
  const list = $('steps');
  list.replaceChildren();
  for (const s of steps || []) {
    const li = el('li', `step ${stateClass[s.state] || 'is-todo'}`);
    li.append(el('span', 'num', `Step ${s.id}`), el('span', 'title', s.title), el('span', `tool ${toolClass(s.tool)}`, s.tool),
      el('span', 'state', s.state), el('span', 'summary', s.summary));
    list.append(li);
  }
}

function renderChecks(status) {
  const list = $('checks');
  list.replaceChildren();
  for (const c of status.checks || []) {
    const li = el('li', c.ok ? 'ok' : 'ko');
    li.append(el('span', 'mark', c.ok ? '✓' : '✗'), el('span', '', c.name), el('span', 'detail', c.detail || ''));
    list.append(li);
  }
  $('deep-at').textContent = status.deepCheckAt
    ? `Last check inside the VMs: ${fmtTime(status.deepCheckAt)}`
    : 'No check inside the VMs yet: use the Check button.';
}

function renderInfra(status) {
  const dl = $('infra');
  dl.replaceChildren();
  const add = (k, v) => { dl.append(el('dt', '', k), el('dd', '', v)); };
  for (const vm of status.vms || []) add(vm.name, `${vm.power} · ${vm.size} · ${vm.ip || ''}`);
  if (status.sqlmi) {
    const dbs = (status.sqlmi.databases || []).map((d) => d.name).join(', ');
    add('SQL Managed Instance', `${status.sqlmi.state}${dbs ? ' · ' + dbs : ' · no database'}`);
  }
  if (status.appService) {
    const h = status.appService.health;
    add('App Service', h ? `${status.appService.state} · ${h.webHost} → ${h.dbEngine}` : `${status.appService.state} · website not deployed yet`);
  }
  if (status.legacy && status.legacy.site) {
    const site = status.legacy.site;
    add('Old website', site.status === 'ok' ? `${site.webHost} → ${site.dbEngine}` : `in error: ${site.error || ''}`);
  }
  if (status.prerequisites && status.prerequisites.verdict) {
    const p = status.prerequisites;
    add('Prerequisite plan', `${p.verdict} · ${p.blockingMissing} missing, ${p.blockingUnknown} without evidence${p.evidence ? ' · evidence register ready' : ''}`);
  }
  if (status.catalyst) {
    const waves = (status.catalyst.waves || []).map((w) => `${w.name} (${w.state})`).join(', ');
    add('Azure Catalyst', `${status.catalyst.project} · ${status.catalyst.discovered} server(s) discovered${waves ? ' · waves: ' + waves : ''}`);
  }
}

function render(status) {
  const ready = $('ready');
  if (!status) {
    ready.className = 'ready';
    $('ready-text').textContent = 'No state yet: use Check';
    return;
  }
  ready.className = `ready ${status.ready ? 'is-ok' : 'is-ko'}`;
  $('ready-text').textContent = `Ready for the demo: ${status.ready ? 'yes' : 'no'}`;
  renderSteps(status.steps);
  renderChecks(status);
  renderInfra(status);
  setLink('open-catalyst', status.catalyst && status.catalyst.portalUrl);
  setLink('open-site', status.appService && status.appService.url);
  setLink('open-rg', status.azure && status.azure.portalRg);
  setLink('open-repo', status.github && status.github.repoUrl);
  const prs = (status.github && status.github.pullRequests) || [];
  setLink('open-pr', prs.length ? prs[0].url : null);
  $('updated').textContent = `State from ${fmtTime(status.generatedAt)} (${status.ageSeconds} s ago)`;
}

function renderJob(job) {
  const busy = Boolean(job && job.running);
  document.querySelectorAll('[data-phase]').forEach((b) => { b.disabled = busy; });
  if (!job) return;
  const label = `${job.phase}${job.deep ? ' (deep check)' : ''}`;
  $('job-line').textContent = job.running
    ? `Running: ${label}, since ${fmtTime(job.startedAt)}`
    : `Last action: ${label}, ${job.exitCode === 0 ? 'succeeded' : 'failed (code ' + job.exitCode + ')'} at ${fmtTime(job.endedAt)}`;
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
    $('ready-text').textContent = 'Cockpit unreachable';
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
  const show = async () => {
    $('artifact-body').textContent = select.value
      ? await (await fetch(`/api/artifact?path=${encodeURIComponent(select.value)}`)).text()
      : 'No skill result yet (artifacts/ folder is empty).';
  };
  select.onchange = show;
  await show();
  $('viewer').showModal();
});

refresh();
setInterval(refresh, 5000);
