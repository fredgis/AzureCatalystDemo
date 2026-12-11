'use strict';

// "Data flow" tab: the 6 steps of the journey, what each one reads (from outside the chain, or from an earlier
// step) and what it writes. Cards are HTML; the arrows are an SVG drawn over them from their measured positions,
// so the graph follows the width of the page. No framework, no build step.
const DataFlow = (() => {
  const NS = 'http://www.w3.org/2000/svg';

  const STEPS = [
    { id: 1, title: 'Discover', tool: 'catalyst', icon: 'catalyst', toolName: 'Azure Catalyst',
      how: 'Appliance inventory, then Assess > Azure SQL',
      source: { icon: 'server', label: 'CONTOSO-SQL14', detail: 'SQL Server 2014, 2 databases, IIS website', from: 'Customer datacenter (simulated)' },
      outputs: [
        { id: 'discovery', icon: 'search', label: 'Discovery', detail: 'Server, SQL instance, databases, IIS sites', where: 'In the Catalyst project', feeds: [3] },
        { id: 'assessment', icon: 'catalyst', label: 'Azure SQL assessment', detail: 'Readiness per target, blocking issues', where: 'In the Catalyst project', feeds: [3, 5] },
      ] },
    { id: 2, title: 'Read the code', tool: 'modernize', icon: 'code', toolName: 'Modernize CLI',
      how: 'modernize assess',
      source: { icon: 'repo', label: 'contoso-orders', detail: 'Website source, tag legacy-2014', from: 'GitHub' },
      outputs: [
        { id: 'code', icon: 'code', label: 'Code analysis', file: '02-code-insights/aggregate-report.json', detail: 'Framework, packages, SQL login in web.config', note: 'Can also go to Catalyst (Add code insights)', feeds: [3, 4] },
      ] },
    { id: 3, title: 'Decide', tool: 'skills', icon: 'check', toolName: 'SQL skills',
      how: 'recommend-migration-path, then generate-migration-prerequisite-plan',
      source: { icon: 'building', label: 'Customer answers', detail: 'Downtime, RPO and RTO, region, authentication', from: 'config/customer-answers.json' },
      outputs: [
        { id: 'recommendation', icon: 'check', label: 'Recommendation', file: '03-recommendation.json', detail: 'Target and migration method', feeds: [4] },
        { id: 'prereq', icon: 'document', label: 'Prerequisite plan', file: '03-prerequisite-plan.json', detail: 'Checklist, owners, evidence to collect', feeds: [5] },
      ] },
    { id: 4, title: 'Adapt the code', tool: 'modernize', icon: 'code', toolName: 'Modernize CLI',
      how: 'modernize plan create, then plan execute',
      source: { icon: 'cloud', label: 'Azure targets', detail: 'SQL MI and App Service settings', from: 'Read live from Azure' },
      outputs: [
        { id: 'pr', icon: 'repo', label: 'Pull request', detail: 'modernize/to-azure: managed identity, no SQL password', note: 'Reviewed, then deployed' },
        { id: 'deploy', icon: 'globe', label: 'New website deployed', file: '04-deploy.json', detail: 'App Service, waiting page until switch-over', feeds: [5] },
      ] },
    { id: 5, title: 'Migrate', tool: 'catalyst', icon: 'catalyst', toolName: 'Azure Catalyst',
      how: 'Evidence, Go skill, freeze, backup, DMS offline, switch-over',
      source: { icon: 'prepare', label: 'Prepare checks', detail: 'Roles, private DNS, TCP 1433, backup read test', from: 'artifacts/03-evidence' },
      outputs: [
        { id: 'go', icon: 'shield', label: 'Go decision', file: '03-prerequisite-plan-with-evidence.json', detail: 'Prerequisite plan re-run with the evidence', note: 'Gates the freeze' },
        { id: 'migrated', icon: 'database', label: 'Databases on SQL MI', file: '05-restore.json, 05-cutover.json', detail: 'Restored by DMS, website switched', feeds: [6] },
      ] },
    { id: 6, title: 'Check', tool: 'skills', icon: 'check', toolName: 'SQL skills',
      how: 'validate-post-migration-data',
      source: { icon: 'database', label: 'Row counts, both sides', detail: 'Collected from CONTOSO-SQL14 on the private network', from: 'artifacts/06-validation-script.json' },
      outputs: [
        { id: 'validation', icon: 'signoff', label: 'Validation report', file: '06-validation.md', detail: 'Tables and row counts compared', note: 'Goes into the migration report' },
      ] },
  ];

  let board = null;
  let svg = null;
  let states = {};
  let focus = null;

  const el = (tag, cls, text) => {
    const n = document.createElement(tag);
    if (cls) n.className = cls;
    if (text !== undefined && text !== null) n.textContent = text;
    return n;
  };
  const icon = (name) => {
    const s = document.createElementNS(NS, 'svg');
    s.setAttribute('class', 'icon');
    s.setAttribute('aria-hidden', 'true');
    const use = document.createElementNS(NS, 'use');
    use.setAttribute('href', `icons.svg#i-${name}`);
    s.append(use);
    return s;
  };
  const svgEl = (tag, attrs) => {
    const n = document.createElementNS(NS, tag);
    for (const [k, v] of Object.entries(attrs)) n.setAttribute(k, v);
    return n;
  };

  function build(container) {
    board = el('div', 'flow-board');
    svg = svgEl('svg', { class: 'flow-wires', 'aria-hidden': 'true' });
    board.append(svg);
    for (const s of STEPS) {
      const col = `${s.id}`;
      const src = el('div', 'flow-src');
      src.style.gridColumn = col;
      src.dataset.step = s.id;
      const head = el('div', 'flow-card-head');
      head.append(el('span', 'flow-card-icon', null), el('strong', '', s.source.label));
      head.firstChild.append(icon(s.source.icon));
      src.append(el('span', 'flow-from', s.source.from), head, el('p', 'flow-detail', s.source.detail));

      const step = el('div', `flow-step t-${s.tool}`);
      step.style.gridColumn = col;
      step.dataset.step = s.id;
      step.tabIndex = 0;
      step.setAttribute('aria-label', `Step ${s.id}, ${s.title}, ${s.toolName}`);
      const dot = el('span', 'flow-dot');
      dot.append(icon(s.icon));
      const badge = el('span', 'flow-badge');
      dot.append(badge);
      const title = el('h3', '');
      title.append(el('span', 'num', `${s.id}.`), document.createTextNode(` ${s.title}`));
      const chip = el('span', `chip t-${s.tool}`, s.toolName);
      step.append(dot, title, chip, el('p', 'flow-how', s.how));

      const outs = el('div', 'flow-outs');
      outs.style.gridColumn = col;
      for (const o of s.outputs) {
        const card = el('div', `flow-out t-${s.tool}`);
        card.dataset.out = o.id;
        card.dataset.step = s.id;
        const h = el('div', 'flow-card-head');
        const ic = el('span', 'flow-card-icon');
        ic.append(icon(o.icon));
        h.append(ic, el('strong', '', o.label));
        card.append(h);
        if (o.file) card.append(el('code', 'flow-file', o.file));
        else if (o.where) card.append(el('span', 'flow-from', o.where));
        card.append(el('p', 'flow-detail', o.detail));
        const foot = el('div', 'flow-feeds');
        for (const t of o.feeds || []) {
          const target = STEPS.find((x) => x.id === t);
          const tag = el('span', `flow-feed t-${target.tool}`);
          tag.append(icon('arrow'), document.createTextNode(`Step ${t}`));
          foot.append(tag);
        }
        if (o.note) foot.append(el('span', 'flow-note', o.note));
        card.append(foot);
        outs.append(card);
      }
      board.append(src, step, outs);
    }
    container.append(board);

    // Hover or focus on a step or a card: keep its arrows in front, fade the others.
    board.addEventListener('mouseover', (e) => setFocus(e.target.closest('[data-step]')));
    board.addEventListener('mouseleave', () => setFocus(null));
    board.addEventListener('focusin', (e) => setFocus(e.target.closest('[data-step]')));
    board.addEventListener('focusout', () => setFocus(null));
    new ResizeObserver(() => draw()).observe(board);
  }

  function setFocus(node) {
    const key = node ? (node.dataset.out ? `out:${node.dataset.out}` : `step:${node.dataset.step}`) : null;
    if (key === focus) return;
    focus = key;
    board.classList.toggle('has-focus', Boolean(key));
    for (const w of svg.querySelectorAll('[data-wire]')) {
      let on = false;
      if (key && key.startsWith('out:')) on = (w.dataset.out || '').split(' ').includes(key.slice(4));
      else if (key) on = w.dataset.from === key.slice(5) || (w.dataset.to || '').split(' ').includes(key.slice(5));
      w.classList.toggle('is-on', on);
    }
    for (const c of board.querySelectorAll('.flow-out, .flow-step, .flow-src')) {
      let on = false;
      if (key && key.startsWith('out:')) {
        const o = STEPS.flatMap((s) => s.outputs.map((x) => ({ ...x, step: s.id }))).find((x) => x.id === key.slice(4));
        on = c.dataset.out === o.id || (c.classList.contains('flow-step') && ((o.feeds || []).includes(+c.dataset.step) || +c.dataset.step === o.step));
      } else if (key) {
        const id = +key.slice(5);
        const s = STEPS.find((x) => x.id === id);
        on = +c.dataset.step === id
          || (c.classList.contains('flow-out') && STEPS.some((x) => x.outputs.some((o) => o.id === c.dataset.out && (o.feeds || []).includes(id))))
          || (c.classList.contains('flow-step') && s.outputs.some((o) => (o.feeds || []).includes(+c.dataset.step)));
      }
      c.classList.toggle('is-lit', on);
    }
  }

  // Wires: source to step (grey), step to what it writes (its tool colour), and each output to the later steps
  // that read it. Those run up the gutter on the right of their column, along a lane of the band between the
  // steps and the outputs, then up into the step. Lanes are ordered to keep crossings few.
  function draw() {
    if (!board || !board.offsetParent) return;
    const outer = board.getBoundingClientRect();
    const box = { left: outer.left + board.clientLeft, top: outer.top + board.clientTop };
    // Sized to the padding box: the border-box size overflows the board by its border and adds scroll bars.
    const w = board.clientWidth;
    const h = board.clientHeight;
    svg.setAttribute('viewBox', `0 0 ${w} ${h}`);
    svg.setAttribute('width', w);
    svg.setAttribute('height', h);
    svg.replaceChildren();
    const r = (node) => {
      const b = node.getBoundingClientRect();
      return { l: b.left - box.left, t: b.top - box.top, r: b.right - box.left, b: b.bottom - box.top, cx: (b.left + b.right) / 2 - box.left, cy: (b.top + b.bottom) / 2 - box.top };
    };
    const defs = svgEl('defs', {});
    for (const kind of ['catalyst', 'modernize', 'skills', 'neutral', 'done']) {
      const m = svgEl('marker', { id: `fa-${kind}`, viewBox: '0 0 10 10', refX: 8, refY: 5, markerWidth: 7, markerHeight: 7, orient: 'auto-start-reverse' });
      m.append(svgEl('path', { d: 'M0,0 L10,5 L0,10 z', class: `fa fa-${kind}` }));
      defs.append(m);
    }
    svg.append(defs);

    const stepBox = {};
    const outBox = {};
    const gutter = parseFloat(getComputedStyle(board).columnGap) || 28;
    for (const s of STEPS) {
      stepBox[s.id] = r(board.querySelector(`.flow-step[data-step="${s.id}"]`));
      for (const o of s.outputs) outBox[o.id] = r(board.querySelector(`.flow-out[data-out="${o.id}"]`));
    }
    const bandTop = Math.max(...Object.values(stepBox).map((b) => b.b));
    const bandBottom = Math.min(...Object.values(outBox).map((b) => b.t));

    // The journey line between the step cards, green once the step on its left is done.
    for (const s of STEPS.slice(0, -1)) {
      const a = stepBox[s.id];
      const b = stepBox[s.id + 1];
      const y = a.t + 44;
      const done = states[s.id] === 'done';
      svg.append(svgEl('line', { x1: a.r + 2, y1: y, x2: b.l - 2, y2: y, class: `flow-rail${done ? ' is-done' : ''}` }));
    }

    // Step-to-output arrows are drawn last, over a casing, so they bridge the lanes instead of being cut by them.
    const produce = [];
    for (const s of STEPS) {
      const src = r(board.querySelector(`.flow-src[data-step="${s.id}"]`));
      const st = stepBox[s.id];
      svg.append(wire(`M${st.cx},${src.b + 2} L${st.cx},${st.t - 3}`, 'neutral', { from: `src${s.id}`, to: s.id }));
      const first = outBox[s.outputs[0].id];
      // Arrows into a step land on the left half of its card; the arrow to its outputs leaves from the right.
      const x = st.r - 28;
      const d = `M${x},${st.b + 2} L${x},${first.t - 3}`;
      produce.push(svgEl('path', { d, class: 'flow-casing' }), wire(d, s.tool, { from: s.id, to: `out${s.id}`, out: s.outputs.map((o) => o.id).join(' ') }, 'is-produce'));
    }

    // Edges from an output to a later step.
    const edges = [];
    for (const s of STEPS) {
      s.outputs.forEach((o, k) => (o.feeds || []).forEach((t) => edges.push({ from: s.id, to: t, out: o.id, card: k, tool: s.tool })));
    }
    edges.sort((a, b) => a.from - b.from || a.to - b.to || a.card - b.card);
    // An edge sits below every earlier edge its span overlaps; edges that do not overlap share lanes.
    const span = (e) => [stepBox[e.from].r + gutter / 2, stepBox[e.to].cx];
    for (const e of edges) {
      const [a1, a2] = span(e);
      e.lane = 0;
      for (const p of edges) {
        if (p === e || p.lane === undefined) continue;
        const [b1, b2] = span(p);
        if (a1 < b2 && b1 < a2) e.lane = Math.max(e.lane, p.lane + 1);
      }
    }
    const lanes = Math.max(...edges.map((e) => e.lane)) + 1;
    // The first lane keeps some room under the steps, so every arrow climbs a visible length into its card.
    const pitch = Math.min(18, (bandBottom - bandTop - 50) / Math.max(1, lanes - 1));
    const laneY = (n) => bandTop + 32 + n * pitch;

    // One trunk per output: its edges share the same climb up the gutter and branch off at their lanes.
    // In a gutter, the trunk that reaches the higher lane runs on the left; under a step, higher lanes land on the left.
    const trunks = {};
    for (const e of edges) (trunks[e.out] ||= { out: e.out, from: e.from, tool: e.tool, edges: [] }).edges.push(e);
    const byFrom = {};
    for (const t of Object.values(trunks)) {
      t.top = Math.min(...t.edges.map((e) => e.lane));
      (byFrom[t.from] ||= []).push(t);
    }
    for (const list of Object.values(byFrom)) {
      list.sort((a, b) => a.top - b.top);
      list.forEach((t, i) => { t.gx = stepBox[t.from].r + gutter / 2 + (i - (list.length - 1) / 2) * Math.min(16, (gutter - 8) / Math.max(1, list.length - 1)); });
    }
    const byTo = {};
    for (const e of edges) (byTo[e.to] ||= []).push(e);
    for (const list of Object.values(byTo)) {
      list.sort((a, b) => a.lane - b.lane);
      const st = stepBox[list[0].to];
      const from = st.l + 30;
      const to = st.cx + 18;
      list.forEach((e, i) => { e.tx = list.length === 1 ? (from + to) / 2 : from + (i * (to - from)) / (list.length - 1); });
    }
    for (const t of Object.values(trunks)) {
      const card = outBox[t.out];
      const sy = card.t + 22;
      const k = 7;
      const paths = t.edges.map((e) => {
        const ly = laneY(e.lane);
        const ty = stepBox[e.to].b + 3;
        const d = `M${card.r},${sy} L${t.gx - k},${sy} Q${t.gx},${sy} ${t.gx},${sy - k} L${t.gx},${ly + k} Q${t.gx},${ly} ${t.gx + k},${ly}`
          + ` L${e.tx - k},${ly} Q${e.tx},${ly} ${e.tx},${ly - k} L${e.tx},${ty}`;
        return { e, d };
      });
      // Casings first, then the strokes: a branch must not cut its own trunk.
      for (const p of paths) svg.append(svgEl('path', { d: p.d, class: 'flow-casing' }));
      for (const p of paths) svg.append(wire(p.d, t.tool, { from: p.e.from, to: p.e.to, out: t.out }, 'is-feed'));
      const port = svgEl('circle', { cx: card.r, cy: sy, r: 4, class: `flow-port fa-${t.tool}`, 'data-wire': '' });
      Object.assign(port.dataset, { from: t.from, to: t.edges.map((e) => e.to).join(' '), out: t.out });
      svg.append(port);
    }
    svg.append(...produce);
    if (focus) { const f = focus; focus = null; setFocus(f.startsWith('out:') ? board.querySelector(`[data-out="${f.slice(4)}"]`) : board.querySelector(`.flow-step[data-step="${f.slice(5)}"]`)); }
  }

  function wire(d, kind, data, extra = '') {
    const p = svgEl('path', { d, class: `flow-wire w-${kind} ${extra}`.trim(), 'marker-end': `url(#fa-${kind})`, 'data-wire': '' });
    for (const [k, v] of Object.entries(data)) p.dataset[k] = String(v);
    return p;
  }

  return {
    init(container) { if (!board) build(container); },
    // Step states from the Status phase: done, current or next, as on the journey.
    update(steps) {
      states = {};
      for (const s of steps || []) states[s.id] = s.state;
      if (!board) return;
      for (const node of board.querySelectorAll('.flow-step')) {
        const state = states[node.dataset.step] || 'next';
        node.classList.toggle('is-done', state === 'done');
        node.classList.toggle('is-current', state === 'current');
        node.classList.toggle('is-next', state !== 'done' && state !== 'current');
        const badge = node.querySelector('.flow-badge');
        badge.replaceChildren();
        if (state === 'done') badge.append(icon('ok'));
        else if (state === 'current') badge.append(icon('wait'));
      }
      draw();
    },
    draw,
  };
})();
