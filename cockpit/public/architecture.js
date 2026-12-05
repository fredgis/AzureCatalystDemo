'use strict';

// Architecture diagrams of the cockpit: before, during the migration (live) and after.
// Each diagram is declared below (zones, nodes, arrows, numbered badges) and drawn as SVG with the
// official Azure architecture icons (azure-icons.svg). The same drawing is exported to docs/media/
// by cockpit/tools/export-diagrams.py, so the README shows exactly what the cockpit shows.

(function () {
  const NS = 'http://www.w3.org/2000/svg';

  // Styles live inside each SVG, so an exported file looks the same as the cockpit.
  const STYLE = `
    .bg { fill: #ffffff; }
    text { font-family: "Segoe UI", "Segoe UI Variable Text", system-ui, sans-serif; fill: #323130; }
    .zone rect { fill: #f3f2f1; stroke: #a19f9d; stroke-width: 1.2; stroke-dasharray: 6 4; }
    .zone.azure rect { fill: #f2f8fd; stroke: #0078d4; stroke-dasharray: none; }
    .zone.box rect { fill: #ffffff; stroke: #c8c6c4; stroke-dasharray: none; }
    .zone.vnet rect { fill: none; stroke: #0078d4; stroke-dasharray: 5 4; }
    .zone.subnet rect { fill: #ffffff; stroke: #8a8886; stroke-dasharray: 2 3; }
    .zone-title { font-size: 14px; font-weight: 600; fill: #323130; }
    .zone.azure .zone-title, .zone.vnet .zone-title { fill: #005a9e; }
    .zone.box .zone-title, .zone.subnet .zone-title { font-size: 13px; fill: #605e5c; }
    .label { font-size: 16px; font-weight: 600; }
    .sub { font-size: 14px; fill: #605e5c; }
    .state { font-size: 14px; font-weight: 600; fill: #605e5c; }
    .halo { fill: #ffffff; }
    .ring { fill: none; stroke: none; stroke-width: 3; }
    .edge path { fill: none; stroke: #484644; stroke-width: 2; marker-end: url(#arrow); }
    .edge.dashed path { stroke-dasharray: 7 5; }
    .edge.plain path { marker-end: none; }
    .edge-label { font-size: 15px; font-weight: 600; fill: #323130; paint-order: stroke; stroke: #ffffff; stroke-width: 6px; stroke-linejoin: round; }
    .badge circle { stroke: #ffffff; stroke-width: 2; }
    .badge text { font-size: 14px; font-weight: 700; fill: #ffffff; text-anchor: middle; }
    .m-default { fill: #484644; } .m-idle { fill: #605e5c; } .m-active { fill: #0f6cbd; } .m-done { fill: #107c10; }
    .badge.pain circle { fill: #d13438; }
    .badge.gain circle { fill: #107c10; }
    .badge.catalyst circle { fill: #0f6cbd; }
    .badge.modernize circle { fill: #24292f; }
    .badge.skills circle { fill: #038387; }
    .live .edge path { stroke: #605e5c; stroke-width: 2; stroke-dasharray: 7 5; marker-end: url(#arrow-idle); }
    .live .edge.is-active path { stroke: #0f6cbd; stroke-width: 3; marker-end: url(#arrow-active); }
    .live .edge.is-done path { stroke: #107c10; stroke-width: 2.6; stroke-dasharray: none; marker-end: url(#arrow-done); }
    .live .edge.is-done.dashed path { stroke-dasharray: 7 5; }
    .live .node.is-ok .ring { stroke: #107c10; }
    .live .node.is-warn .ring { stroke: #bc4b09; }
    .live .node.is-error .ring { stroke: #b10e1c; }
    .live .node.is-todo .ring { stroke: #a19f9d; stroke-dasharray: 4 4; }
    .live .node.is-off use { opacity: .45; }
    .live .node.is-ok .state { fill: #107c10; }
    .live .node.is-warn .state { fill: #bc4b09; }
    .live .node.is-error .state { fill: #b10e1c; }
    [class*="focus-"] .edge, [class*="focus-"] .badge.step { opacity: .3; transition: opacity .3s; }
    .focus-1 .s1, .focus-2 .s2, .focus-3 .s3, .focus-4 .s4, .focus-5 .s5, .focus-6 .s6 { opacity: 1 !important; }
    @media (prefers-reduced-motion: no-preference) {
      .live .edge.is-active path { animation: arch-flow .9s linear infinite; }
      @keyframes arch-flow { from { stroke-dashoffset: 22; } to { stroke-dashoffset: 0; } }
    }`;

  // Tool of each demo step, for the colour of its numbered badge.
  const STEP_TOOL = { 1: 'catalyst', 2: 'modernize', 3: 'skills', 4: 'modernize', 5: 'catalyst', 6: 'skills' };

  const DIAGRAMS = {
    before: {
      title: 'Before: Contoso today',
      viewBox: [1200, 440],
      zones: [
        { kind: 'zone', x: 230, y: 20, w: 950, h: 400, title: 'Contoso datacenter (on-premises)' },
        { kind: 'box', x: 300, y: 70, w: 820, h: 300, title: 'Windows Server 2019, one server for everything', icon: 'az-vm' },
      ],
      nodes: [
        { id: 'users', icon: 'az-users', x: 110, y: 200, label: ['Contoso staff'], sub: ['web browser, intranet'] },
        { id: 'oldSite', icon: 'az-website', x: 480, y: 200, label: ['IIS website', 'Contoso Orders'], sub: ['ASP.NET MVC 5', '.NET Framework 4.7.2'] },
        { id: 'sql14', icon: 'az-sqlserver', x: 940, y: 200, label: ['SQL Server 2014 SP3', 'Express edition'], sub: ['ContosoOrders + ContosoArchive', 'with a cross-database view'] },
      ],
      edges: [
        { points: [[144, 200], [440, 200]], label: 'HTTP', at: [292, 186], anchor: 'middle' },
        { points: [[520, 200], [900, 200]], label: 'SQL login + password in web.config', at: [710, 186], anchor: 'middle' },
      ],
      badges: [
        { n: 1, kind: 'pain', x: 964, y: 178 },
        { n: 2, kind: 'pain', x: 546, y: 200 },
        { n: 3, kind: 'pain', x: 664, y: 90 },
      ],
      legend: [
        { n: 1, kind: 'pain', text: 'SQL Server 2014 is out of support since July 2024: no more security updates.' },
        { n: 2, kind: 'pain', text: 'The website password sits in a file on the server.' },
        { n: 3, kind: 'pain', text: 'One server does everything: no high availability, backups by hand.' },
      ],
    },

    during: {
      title: 'During: the migration, live',
      live: true,
      viewBox: [1200, 580],
      zones: [
        { kind: 'zone', x: 30, y: 140, w: 470, h: 420, title: 'Contoso datacenter (private)' },
        { kind: 'box', x: 50, y: 170, w: 430, h: 135, title: 'CONTOSO-APPL', icon: 'az-vm' },
        { kind: 'box', x: 50, y: 325, w: 430, h: 160, title: 'CONTOSO-SQL14', icon: 'az-vm' },
        { kind: 'zone azure', x: 700, y: 140, w: 480, h: 420, title: 'Azure, Sweden Central (private)' },
      ],
      nodes: [
        { id: 'catalyst', icon: 'az-migrate', x: 600, y: 42, label: ['Azure Catalyst'], state: true },
        { id: 'pc', icon: 'az-device', x: 880, y: 42, label: ['Presenter PC'], sub: ['Modernize CLI, SQL skills'] },
        { id: 'github', icon: 'gh-github', x: 1100, y: 42, size: 40, label: ['GitHub'], sub: ['contoso-orders'] },
        { id: 'appliance', icon: 'az-migrate', x: 380, y: 225, label: ['Catalyst appliance'], state: true },
        { id: 'oldSite', icon: 'az-website', x: 150, y: 385, label: ['Old website'], sub: ['IIS'], state: true },
        { id: 'sql14', icon: 'az-sqlserver', x: 380, y: 385, label: ['SQL Server 2014'], state: true },
        { id: 'peering', icon: 'az-peering', x: 600, y: 385, size: 40, label: ['Network peering'], sub: ['(the customer VPN)'] },
        { id: 'storage', icon: 'az-storage', x: 820, y: 385, label: ['Backup storage'], sub: ['private endpoint'], state: true },
        { id: 'newSite', icon: 'az-appservice', x: 1100, y: 230, label: ['New website'], sub: ['App Service'], state: true },
        { id: 'sqlmi', icon: 'az-sqlmi', x: 1100, y: 385, label: ['SQL Managed', 'Instance'], state: true },
      ],
      edges: [
        { id: 'discovery', step: 1, badge: true, points: [[414, 225], [600, 225], [600, 126]], label: 'inventory, performance', at: [446, 210] },
        { id: 'winrm', step: 1, dashed: true, points: [[380, 302], [380, 352]] },
        { id: 'pr', step: 4, badge: true, points: [[914, 42], [1072, 42]], label: 'pull request', at: [948, 26] },
        { id: 'deploy', step: 4, badge: true, points: [[1100, 112], [1100, 196]], label: 'deploy', at: [1132, 154] },
        { id: 'backup', step: 5, badge: true, points: [[414, 385], [784, 385]], label: 'final backups', at: [446, 369] },
        { id: 'restore', step: 5, badge: true, points: [[856, 385], [1064, 385]], label: 'restore (wave)', at: [884, 369] },
        { id: 'switch', step: 5, points: [[1100, 327], [1100, 352]], label: 'managed identity', at: [1088, 340], anchor: 'end' },
        { id: 'validate', step: 6, badge: true, dashed: true, points: [[380, 464], [380, 530], [1100, 530], [1100, 486]], label: 'same tables, same rows?', at: [560, 514] },
      ],
      badges: [
        { n: 2, step: 2, x: 1062, y: 14 },
        { n: 3, step: 3, x: 841, y: 14 },
      ],
      legend: [
        { n: 1, step: 1, text: 'The appliance sends the inventory and the performance of the server to Catalyst.' },
        { n: 2, step: 2, text: 'The Modernize CLI reads the website code in GitHub, as it runs on the old server (tag legacy-2014). Not sent to Catalyst yet.' },
        { n: 3, step: 3, text: 'The SQL skills choose the target and list the prerequisites.' },
        { n: 4, step: 4, text: 'The modernized code goes to GitHub as a pull request, then to App Service.' },
        { n: 5, step: 5, text: 'The Catalyst wave moves the databases: final backups, then a restore on SQL Managed Instance.' },
        { n: 6, step: 6, text: 'The validation skill compares both sides.' },
      ],
    },

    after: {
      title: 'After: Contoso on Azure',
      viewBox: [1200, 500],
      zones: [
        { kind: 'zone azure', x: 230, y: 20, w: 950, h: 460, title: 'Azure, Sweden Central' },
        { kind: 'vnet', x: 560, y: 70, w: 590, h: 380, title: 'Virtual network', icon: 'az-vnet' },
        { kind: 'subnet', x: 590, y: 225, w: 190, h: 150, title: 'Integration subnet' },
        { kind: 'subnet', x: 820, y: 120, w: 300, h: 300, title: 'SQL Managed Instance subnet' },
      ],
      nodes: [
        { id: 'entra', icon: 'az-signin', x: 110, y: 90, label: ['Microsoft Entra ID'], sub: ['sign-in, identities'] },
        { id: 'users', icon: 'az-users', x: 110, y: 300, label: ['Contoso staff'], sub: ['web browser'] },
        { id: 'newSite', icon: 'az-appservice', x: 400, y: 300, label: ['App Service', 'Contoso Orders'], sub: ['modernized code', 'managed identity'] },
        { id: 'identity', icon: 'az-identity', x: 441, y: 261, size: 26 },
        { id: 'sqlmi', icon: 'az-sqlmi', x: 970, y: 300, label: ['SQL Managed Instance'], sub: ['General Purpose, 4 vCores', 'ContosoOrders, ContosoArchive'] },
      ],
      edges: [
        { points: [[144, 300], [362, 300]], label: 'HTTPS', at: [300, 286], anchor: 'middle' },
        { dashed: true, points: [[110, 264], [110, 176]], label: 'sign-in', at: [122, 222] },
        { dashed: true, points: [[400, 262], [400, 90], [146, 90]], label: 'identity tokens', at: [320, 76], anchor: 'middle' },
        { points: [[438, 300], [932, 300]], label: 'private, port 1433, no password', at: [685, 286], anchor: 'middle' },
      ],
      badges: [
        { n: 1, kind: 'gain', x: 994, y: 278 },
        { n: 2, kind: 'gain', x: 457, y: 249 },
        { n: 3, kind: 'gain', x: 730, y: 90 },
        { n: 4, kind: 'gain', x: 134, y: 68 },
      ],
      legend: [
        { n: 1, kind: 'gain', text: 'SQL Managed Instance: a supported engine, patched and backed up by Azure.' },
        { n: 2, kind: 'gain', text: 'No password anywhere: the website signs in with its managed identity.' },
        { n: 3, kind: 'gain', text: 'Private network: the database has no public endpoint.' },
        { n: 4, kind: 'gain', text: 'Every user signs in with Microsoft Entra ID.' },
      ],
    },
  };

  const el = (tag, attrs = {}, children = []) => {
    const n = document.createElementNS(NS, tag);
    for (const [k, v] of Object.entries(attrs)) if (v !== undefined && v !== null && v !== false) n.setAttribute(k, v);
    for (const c of [].concat(children)) if (c) n.append(c);
    return n;
  };
  const lines = (x, y, values, cls, anchor = 'middle', step = 17) => values.map((v, i) => el('text', { x, y: y + i * step, class: cls, 'text-anchor': anchor }, [document.createTextNode(v)]));
  const use = (id, x, y, size) => el('use', { href: `#${id}`, x: x - size / 2, y: y - size / 2, width: size, height: size });
  const arrow = (id, cls) => el('marker', { id, viewBox: '0 0 10 10', refX: 9, refY: 5, markerWidth: 7, markerHeight: 7, orient: 'auto-start-reverse' },
    [el('path', { d: 'M0,0 L10,5 L0,10 z', class: cls })]);

  function badge(b) {
    const kind = b.kind || STEP_TOOL[b.step];
    return el('g', { class: `badge ${kind}${b.step ? ` step s${b.step}` : ''}` }, [
      el('circle', { cx: b.x, cy: b.y, r: 11 }),
      el('text', { x: b.x, y: b.y + 4.5 }, [document.createTextNode(String(b.n))]),
    ]);
  }

  function draw(key) {
    const d = DIAGRAMS[key];
    const [w, h] = d.viewBox;
    const svg = el('svg', { viewBox: `0 0 ${w} ${h}`, role: 'img', 'aria-label': d.title, class: d.live ? 'arch live' : 'arch' });
    svg.append(el('title', {}, [document.createTextNode(d.title)]));
    svg.append(el('style', {}, [document.createTextNode(STYLE)]));
    svg.append(el('defs', {}, [arrow('arrow', 'm-default'), arrow('arrow-idle', 'm-idle'), arrow('arrow-active', 'm-active'), arrow('arrow-done', 'm-done')]));
    svg.append(el('rect', { class: 'bg', x: 0, y: 0, width: w, height: h }));

    for (const z of d.zones) {
      const g = el('g', { class: `zone ${z.kind}` }, [el('rect', { x: z.x, y: z.y, width: z.w, height: z.h, rx: z.kind.includes('box') || z.kind.includes('subnet') ? 4 : 8 })]);
      const tx = z.x + (z.icon ? 40 : 14);
      if (z.icon) g.append(use(z.icon, z.x + 22, z.y + 20, 22));
      g.append(el('text', { x: tx, y: z.y + 25, class: 'zone-title' }, [document.createTextNode(z.title)]));
      svg.append(g);
    }

    const edgeBadges = [];
    for (const e of d.edges) {
      const path = 'M' + e.points.map((p) => p.join(',')).join(' L');
      const g = el('g', { class: `edge${e.dashed ? ' dashed' : ''}${e.plain ? ' plain' : ''}${e.step ? ` s${e.step}` : ''}`, 'data-edge': e.id }, [el('path', { d: path })]);
      if (e.label) g.append(el('text', { x: e.at[0], y: e.at[1] + 4.5, class: 'edge-label', 'text-anchor': e.anchor || 'start' }, [document.createTextNode(e.label)]));
      // The numbered badge of a step sits just before its label.
      if (e.badge) edgeBadges.push({ n: e.step, step: e.step, x: e.at[0] - 16, y: e.at[1] });
      svg.append(g);
    }

    for (const n of d.nodes) {
      const size = n.size || 52;
      const g = el('g', { class: 'node', 'data-node': n.id });
      if (d.live && n.state) g.append(el('circle', { class: 'ring', cx: n.x, cy: n.y, r: size / 2 + 9 }));
      g.append(el('circle', { class: 'halo', cx: n.x, cy: n.y, r: size / 2 + 5 }));
      g.append(use(n.icon, n.x, n.y, size));
      let y = n.y + size / 2 + 22;
      if (n.label) { g.append(...lines(n.x, y, n.label, 'label', 'middle', 22)); y += n.label.length * 22; }
      if (n.sub) { g.append(...lines(n.x, y, n.sub, 'sub', 'middle', 19)); y += n.sub.length * 19; }
      if (d.live && n.state) g.append(el('text', { x: n.x, y, class: 'state', 'text-anchor': 'middle', 'data-role': 'state' }));
      svg.append(g);
    }

    for (const b of [...d.badges, ...edgeBadges]) svg.append(badge(b));
    return svg;
  }

  // Live state of the "during" diagram: nodes get a coloured ring and a state line, arrows follow the steps.
  // hint: what the state means and what to do, shown when the pointer rests on the box.
  function setNode(svg, id, state, text, hint) {
    const node = svg.querySelector(`[data-node="${id}"]`);
    if (!node) return;
    node.setAttribute('class', `node is-${state}`);
    const t = node.querySelector('[data-role="state"]');
    if (t) t.textContent = text;
    let tip = node.querySelector(':scope > title');
    if (hint) {
      if (!tip) { tip = document.createElementNS(NS, 'title'); node.prepend(tip); }
      tip.textContent = hint;
    } else if (tip) tip.remove();
  }

  function setEdge(svg, id, state) {
    const edge = svg.querySelector(`[data-edge="${id}"]`);
    if (!edge) return;
    edge.classList.remove('is-active', 'is-done');
    if (state) edge.classList.add(`is-${state}`);
  }

  function update(svg, st) {
    if (!svg || !st) return;
    const vm = (role) => (st.vms || []).find((v) => v.role === role);
    const on = (v) => v && v.power === 'running';
    const src = vm('source');
    const apl = vm('appliance');
    const legacy = st.legacy || {};
    const site = legacy.site || null;

    if (!src) setNode(svg, 'oldSite', 'todo', 'not deployed');
    else if (!on(src)) setNode(svg, 'oldSite', 'off', `server ${src.power}`);
    else if (!site) setNode(svg, 'oldSite', 'todo', 'not checked yet');
    else if (site.status === 'ok') setNode(svg, 'oldSite', 'ok', 'online');
    else if (site.status === 'maintenance') setNode(svg, 'oldSite', 'warn', 'maintenance page');
    else setNode(svg, 'oldSite', 'error', 'not answering');

    if (!src) setNode(svg, 'sql14', 'todo', 'not deployed');
    else if (!on(src)) setNode(svg, 'sql14', 'off', `server ${src.power}`);
    else if (legacy.sql && legacy.sql.version) setNode(svg, 'sql14', 'ok', `${legacy.sql.version}, ${(legacy.databases || []).length} databases`);
    else setNode(svg, 'sql14', 'ok', 'running');

    const registered = Boolean(st.appliance && st.appliance.registered);
    if (!apl) setNode(svg, 'appliance', 'todo', 'not deployed');
    else if (!on(apl)) setNode(svg, 'appliance', 'off', 'stopped');
    else if (registered) setNode(svg, 'appliance', 'ok', 'registered');
    else if (legacy.applianceListening) {
      setNode(svg, 'appliance', 'warn', 'installed, not registered',
        'The appliance software is installed, but the appliance is not registered in a Catalyst project yet, so Catalyst sees nothing. '
        + 'Manual step, once: create the project and the appliance key, then register the appliance through Bastion '
        + '(docs/06-preparation.md, steps 6 to 8). This box turns green by itself at its first signal.');
    }
    else setNode(svg, 'appliance', 'todo', 'to check', 'Not checked inside the VMs yet: use Check.');

    const cat = st.catalyst;
    if (!cat) setNode(svg, 'catalyst', 'todo', 'project to create', 'Created by the Catalyst phase: ./scripts/demo.ps1 -Phase Catalyst (docs/06-preparation.md, step 6).');
    else if (!cat.discovered) setNode(svg, 'catalyst', 'warn', 'discovery in progress');
    else if (!(cat.sqlDatabases || []).length) {
      setNode(svg, 'catalyst', 'warn', 'server found, SQL pending',
        'Catalyst has found the server. The SQL Server instance and its databases come next, through the appliance: up to 24 hours according to Microsoft.');
    }
    else setNode(svg, 'catalyst', 'ok', `${cat.discovered} server, ${cat.sqlDatabases.length} databases`);

    const run = st.run && st.run.source === 'current' ? Object.fromEntries(st.run.items.map((i) => [i.key, i])) : {};
    const backedUp = Boolean(run.backup && run.backup.at);
    setNode(svg, 'storage', backedUp ? 'ok' : 'todo', backedUp ? 'final backups in' : 'ready, empty');

    const mi = st.sqlmi;
    const contoso = ((mi && mi.databases) || []).filter((x) => /^Contoso/.test(x.name));
    const migrated = contoso.length >= 2 && contoso.every((x) => x.status === 'Online');
    if (!mi || mi.state === 'Absent') setNode(svg, 'sqlmi', 'todo', 'not deployed');
    else if (mi.state !== 'Ready') setNode(svg, 'sqlmi', /stop/i.test(mi.state) ? 'off' : 'warn', mi.state.toLowerCase());
    else setNode(svg, 'sqlmi', 'ok', contoso.length ? `${contoso.length} databases ${migrated ? 'online' : 'arriving'}` : 'ready, empty');

    const app = st.appService;
    const health = app && app.health;
    const deployed = Boolean(st.artifacts && st.artifacts.deploy);
    if (!app) setNode(svg, 'newSite', 'todo', 'not deployed');
    else if (app.state !== 'Running') setNode(svg, 'newSite', 'off', String(app.state).toLowerCase());
    else if (health && health.isAzure) setNode(svg, 'newSite', 'ok', 'online on SQL MI');
    else if (deployed) setNode(svg, 'newSite', 'warn', '"coming soon" page');
    else setNode(svg, 'newSite', 'todo', 'waiting for the code');

    // Each flow belongs to a step, and follows the journey: done once its step is behind, live on the current
    // step, not drawn yet after it, even when a rehearsal left results (the journey says "Rehearsed").
    const current = ((st.steps || []).find((s) => s.state === 'current') || { id: 7 }).id;
    const gate = (n, live) => (n < current ? 'done' : n > current ? null : live);
    const sqlSeen = Boolean(cat && cat.discovered && (cat.sqlDatabases || []).length);
    setEdge(svg, 'discovery', gate(1, registered && on(apl) ? (sqlSeen ? 'done' : 'active') : null));
    setEdge(svg, 'winrm', gate(1, registered && on(apl) ? 'done' : null));
    setEdge(svg, 'pr', gate(4, deployed ? 'done' : 'active'));
    setEdge(svg, 'deploy', gate(4, deployed ? 'done' : 'active'));
    setEdge(svg, 'backup', gate(5, backedUp || migrated ? 'done' : 'active'));
    setEdge(svg, 'restore', gate(5, migrated ? 'done' : (backedUp ? 'active' : null)));
    setEdge(svg, 'switch', gate(5, health && health.isAzure ? 'done' : (migrated ? 'active' : null)));
    setEdge(svg, 'validate', gate(6, st.artifacts && st.artifacts.validation ? 'done' : 'active'));
  }

  function focus(svg, step) {
    if (!svg) return;
    for (const c of [...svg.classList]) if (c.startsWith('focus-')) svg.classList.remove(c);
    if (step) svg.classList.add(`focus-${step}`);
  }

  // The 6-step migration workflow, aligned with the keynote banner and dashboard tool colors (no timings).
  const FLOW = [
    { n: 1, title: 'Discover', tool: 'catalyst', toolName: 'Azure Catalyst', icon: 'az-migrate', see: ['Inventory servers, databases', 'and apps; assess readiness'] },
    { n: 2, title: 'Read the code', tool: 'modernize', toolName: 'Modernize CLI', icon: 'gh-copilot', see: ['Scan source for drivers,', 'secrets and cloud blockers'] },
    { n: 3, title: 'Decide', tool: 'skills', toolName: 'SQL skills', icon: 'az-sqlserver', see: ['Pick target, migration path', 'and prerequisite checklist'] },
    { n: 4, title: 'Adapt the code', tool: 'modernize', toolName: 'Modernize CLI', icon: 'gh-copilot', see: ['Move to managed identity,', 'patch CVEs and open a PR'] },
    { n: 5, title: 'Migrate', tool: 'catalyst', toolName: 'Azure Catalyst', icon: 'az-migrate', see: ['Approve Go, move databases', 'and switch the app live'] },
    { n: 6, title: 'Check', tool: 'skills', toolName: 'SQL skills', icon: 'az-sqlserver', see: ['Verify tables and row counts', 'for final wave sign-off'] },
  ];
  const TOOL_COLOR = {
    catalyst: ['#0f6cbd', '#ebf3fc', '#2899f5'],
    modernize: ['#24292f', '#eef0f2', '#4b5563'],
    skills: ['#037579', '#e3f5f4', '#14b8a6'],
  };
  const FLOW_STYLE = `
    text { font-family: "Segoe UI Variable Display", "Segoe UI", system-ui, sans-serif; text-anchor: middle; }
    .eyebrow { font-size: 11.5px; font-weight: 700; letter-spacing: 2.2px; fill: #7cd4ff; }
    .num { font-size: 27px; font-weight: 700; fill: #ffffff; }
    .title { font-size: 16.5px; font-weight: 700; fill: #132030; }
    .tool { font-size: 12px; font-weight: 700; }
    .see { font-family: "Segoe UI Variable Text", "Segoe UI", system-ui, sans-serif; font-size: 12px; fill: #4b5d70; }
    .legend { font-family: "Segoe UI Variable Text", "Segoe UI", system-ui, sans-serif; font-size: 12px; font-weight: 600; fill: #cde3f8; text-anchor: start; }`;

  function drawFlow() {
    const w = 1200;
    const h = 304;
    const svg = el('svg', { viewBox: `0 0 ${w} ${h}`, role: 'img', 'aria-label': 'The 6-step database and application migration workflow' });
    svg.append(el('title', {}, [document.createTextNode('The 6-step database and application migration workflow')]));
    svg.append(el('style', {}, [document.createTextNode(FLOW_STYLE)]));
    const defs = el('defs');
    const mkGrad = (id, x1, y1, x2, y2, stops) => {
      const g = el('linearGradient', { id, x1, y1, x2, y2 });
      stops.forEach(([o, c, op]) => g.append(el('stop', { offset: o, 'stop-color': c, ...(op !== undefined ? { 'stop-opacity': op } : {}) })));
      return g;
    };
    defs.append(
      mkGrad('flow-bg', '0', '0', '1', '1', [['0%', '#040e21'], ['48%', '#091f44'], ['100%', '#05152f']]),
      mkGrad('flow-wave', '0', '0', '1', '0', [['0%', '#1e88e5', '0.18'], ['55%', '#0ea5e9', '0.28'], ['100%', '#14b8a6', '0.32']]),
      mkGrad('flow-track', '0', '0', '1', '0', [['0%', '#38a6ff', '0.55'], ['50%', '#7cd4ff', '0.75'], ['100%', '#2dd4bf', '0.8']]),
      mkGrad('flow-catalyst', '0', '0', '1', '1', [['0%', '#0f6cbd'], ['100%', '#2899f5']]),
      mkGrad('flow-modernize', '0', '0', '1', '1', [['0%', '#1f2328'], ['100%', '#424b57']]),
      mkGrad('flow-skills', '0', '0', '1', '1', [['0%', '#037579'], ['100%', '#0ea5a4']]),
    );
    const shadow = el('filter', { id: 'flow-shadow', x: '-8%', y: '-8%', width: '116%', height: '124%' });
    shadow.append(el('feDropShadow', { dx: '0', dy: '6', stdDeviation: '7', 'flood-color': '#020814', 'flood-opacity': '0.36' }));
    defs.append(shadow);
    svg.append(defs);

    // Keynote dark sapphire backdrop + sweeping luminous wave arcs (matching banner.jpg)
    svg.append(el('rect', { x: 0, y: 0, width: w, height: h, rx: 16, fill: 'url(#flow-bg)' }));
    svg.append(el('path', { d: 'M 0 245 C 290 190, 560 285, 920 170 C 1060 125, 1140 85, 1200 38 L 1200 112 C 1100 175, 980 220, 820 250 C 520 304, 240 248, 0 278 Z', fill: 'url(#flow-wave)' }));
    svg.append(el('path', { d: 'M 0 232 C 320 185, 620 272, 960 148 C 1085 104, 1152 62, 1200 18', fill: 'none', stroke: '#38bdf8', 'stroke-opacity': '0.32', 'stroke-width': '1.6' }));

    // Subtle eyebrow header
    svg.append(el('rect', { x: 430, y: 24, width: 22, height: 2.5, rx: 1.25, fill: '#38a6ff' }));
    svg.append(el('text', { x: w / 2, y: 29, class: 'eyebrow' }, [document.createTextNode('6-STEP MIGRATION WORKFLOW')]));
    svg.append(el('rect', { x: 748, y: 24, width: 22, height: 2.5, rx: 1.25, fill: '#2dd4bf' }));

    const cardW = 172;
    const cardH = 198;
    const gap = 22;
    const startX = (w - (FLOW.length * cardW + (FLOW.length - 1) * gap)) / 2;
    const cardY = 58;
    const circleY = 92;
    const cx = (i) => startX + i * (cardW + gap) + cardW / 2;

    // Luminous connector track behind the step circles + crisp arrow pips between cards
    svg.append(el('rect', { x: cx(0), y: circleY - 1.5, width: cx(FLOW.length - 1) - cx(0), height: 3, rx: 1.5, fill: 'url(#flow-track)' }));
    for (let i = 0; i < FLOW.length - 1; i++) {
      const mx = startX + i * (cardW + gap) + cardW + gap / 2;
      svg.append(el('circle', { cx: mx, cy: cardY + cardH / 2, r: 10, fill: 'rgba(10, 29, 62, 0.92)', stroke: 'rgba(124, 212, 255, 0.55)', 'stroke-width': 1.2 }));
      svg.append(el('path', { d: `M ${mx - 3.5} ${cardY + cardH / 2 - 3.5} L ${mx + 2} ${cardY + cardH / 2} L ${mx - 3.5} ${cardY + cardH / 2 + 3.5}`, fill: 'none', stroke: '#ffffff', 'stroke-width': 1.7, 'stroke-linecap': 'round', 'stroke-linejoin': 'round' }));
    }

    FLOW.forEach((s, i) => {
      const [color, tint] = TOOL_COLOR[s.tool];
      const x = cx(i);
      const left = x - cardW / 2;

      // Bright Fluent 2 white card floating on the keynote backdrop
      const g = el('g', { filter: 'url(#flow-shadow)' });
      g.append(el('rect', { x: left, y: cardY, width: cardW, height: cardH, rx: 14, fill: 'rgba(255, 255, 255, 0.96)', stroke: 'rgba(255, 255, 255, 0.98)', 'stroke-width': 1 }));
      // Top colored accent strip clipped inside card corners
      g.append(el('path', { d: `M ${left + 14} ${cardY} H ${left + cardW - 14} Q ${left + cardW} ${cardY} ${left + cardW} ${cardY + 5} H ${left} Q ${left} ${cardY} ${left + 14} ${cardY} Z`, fill: `url(#flow-${s.tool})` }));
      svg.append(g);

      // Vibrant saturated step circle medallion
      svg.append(el('circle', { cx: x, cy: circleY + 12, r: 29, fill: tint }));
      svg.append(el('circle', { cx: x, cy: circleY + 12, r: 25, fill: `url(#flow-${s.tool})` }));
      svg.append(el('text', { x, y: circleY + 21, class: 'num' }, [document.createTextNode(String(s.n))]));

      // Step title
      svg.append(el('text', { x, y: 158, class: 'title' }, [document.createTextNode(s.title)]));

      // Tool pill with icon + exact dashboard tool color
      const pillW = Math.min(cardW - 22, Math.max(106, s.toolName.length * 7.2 + 34));
      svg.append(el('rect', { x: x - pillW / 2, y: 170, width: pillW, height: 24, rx: 12, fill: tint, stroke: color, 'stroke-opacity': '0.32', 'stroke-width': 1 }));
      svg.append(use(s.icon, x - pillW / 2 + 16, 182, 14));
      svg.append(el('text', { x: x + 9, y: 186, class: 'tool', style: `fill: ${color}` }, [document.createTextNode(s.toolName)]));

      // Crisp 2-line description
      svg.append(...s.see.map((line, k) => el('text', { x, y: 215 + k * 17, class: 'see' }, [document.createTextNode(line)])));
    });

    // Clean bottom legend echoing the 3 dashboard colors
    const legendItems = [
      ['Azure Catalyst · Discover, assess & migrate', '#38a6ff', 176],
      ['Modernize CLI · Scan & adapt code', '#cbd5e1', 514],
      ['SQL Migration Skills · Decide, gate & validate', '#2dd4bf', 798],
    ];
    for (const [label, dotColor, lx] of legendItems) {
      svg.append(el('circle', { cx: lx, cy: 281, r: 4.5, fill: dotColor }));
      svg.append(el('text', { x: lx + 11, y: 285, class: 'legend' }, [document.createTextNode(label)]));
    }
    return svg;
  }

  // A standalone copy: the icons used are copied into the file, nothing is fetched.
  function exportSvg(key, sprite) {
    const svg = key === 'flow' ? drawFlow() : draw(key);
    svg.classList.remove('live');
    const ids = new Set([...svg.querySelectorAll('use')].map((u) => u.getAttribute('href').slice(1)));
    const defs = svg.querySelector('defs');
    for (const id of ids) {
      const symbol = sprite.querySelector(`symbol[id="${id}"]`);
      if (symbol) defs.append(symbol.cloneNode(true));
    }
    return new XMLSerializer().serializeToString(svg);
  }

  window.Architecture = { DIAGRAMS, STEP_TOOL, FLOW, draw, drawFlow, update, focus, exportSvg };
})();
