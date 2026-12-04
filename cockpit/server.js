// Demo cockpit: a local page that follows the demo. No dependency, localhost only.
// It reads .state/status.json (written by `demo.ps1 -Phase Status`) and can run a few demo phases.
// The state refreshes itself in the background, outside the action slot, so it never blocks a button:
// every COCKPIT_REFRESH_SECONDS, every COCKPIT_REFRESH_BUSY_SECONDS while an action or a migration run is
// under way, right after each action and when a result file changes. It pauses while no page is open.
'use strict';

const http = require('node:http');
const fs = require('node:fs');
const path = require('node:path');
const crypto = require('node:crypto');
const { spawn } = require('node:child_process');

const PORT = Number(process.env.COCKPIT_PORT || 8080);
const ROOT = path.resolve(__dirname, '..');
const PUBLIC = path.join(__dirname, 'public');
const MEDIA = path.join(ROOT, 'docs', 'media');
const STATUS_FILE = path.join(ROOT, '.state', 'status.json');
const ARTIFACTS = path.join(ROOT, 'artifacts');
const RESULT_FILE = /\.(md|json|txt|html)$/i;
const IDLE_SECONDS = Number(process.env.COCKPIT_REFRESH_SECONDS ?? 60);
const BUSY_SECONDS = Number(process.env.COCKPIT_REFRESH_BUSY_SECONDS ?? 15);
const VIEWER_GONE_MS = 3 * 60 * 1000;
const ALLOWED_PHASES = new Set(['Status', 'Start', 'Stop', 'Reset', 'Source', 'App', 'Catalyst', 'Appliance',
  'Prepare', 'Freeze', 'Backup', 'Restore', 'Cutover', 'Validation', 'Evidence']);
const TYPES = { '.html': 'text/html; charset=utf-8', '.js': 'text/javascript; charset=utf-8', '.css': 'text/css; charset=utf-8', '.svg': 'image/svg+xml', '.jpg': 'image/jpeg', '.png': 'image/png' };

let job = null; // the action started from the page: { phase, deep, startedAt, endedAt, exitCode, lines[] }
// The background refresh: the Status phase without -Deep, which only reads Azure and artifacts/.
const refresher = { running: false, pending: false, reason: null, startedAt: null, endedAt: null, ok: null, error: null, nextAt: null };
let refreshTimer = null;
let lastViewerAt = 0;

function spawnPhase(phase, deep, onLine, onEnd) {
  const args = ['-NoProfile', '-File', path.join(ROOT, 'scripts', 'demo.ps1'), '-Phase', phase];
  if (deep) args.push('-Deep');
  let ended = false;
  const end = (code) => { if (!ended) { ended = true; onEnd(code); } };
  const child = spawn('pwsh', args, { cwd: ROOT, windowsHide: true, env: { ...process.env, NO_COLOR: '1' } });
  const collect = (chunk) => {
    for (const line of chunk.toString('utf8').split(/\r?\n/)) {
      const clean = line.replace(/\x1b\[[0-9;]*[A-Za-z]/g, '').trimEnd();
      if (clean) onLine(clean);
    }
  };
  child.stdout.on('data', collect);
  child.stderr.on('data', collect);
  child.on('close', end);
  child.on('error', (err) => { onLine(String(err)); end(-1); });
}

const jobRunning = () => Boolean(job && job.endedAt === null);

function runPhase(phase, deep) {
  if (jobRunning()) return false;
  const current = { phase, deep: Boolean(deep), startedAt: new Date().toISOString(), endedAt: null, exitCode: null, lines: [] };
  job = current;
  spawnPhase(phase, deep, (line) => {
    current.lines.push(line);
    if (current.lines.length > 400) current.lines.splice(0, current.lines.length - 400);
  }, (code) => {
    current.exitCode = code;
    current.endedAt = new Date().toISOString();
    // Show the outcome at once; the deep check has just written the state itself.
    if (phase === 'Status') { refresher.pending = false; scheduleRefresh(); } else refreshNow(`after ${phase}`);
  });
  scheduleRefresh();
  return true;
}

// A migration run is under way from the freeze until Reset files it under artifacts/runs/.
function busy() {
  if (jobRunning()) return true;
  const st = readStatus();
  return Boolean(st && st.run && st.run.source === 'current');
}

const refreshEvery = () => (busy() && BUSY_SECONDS > 0 ? Math.min(BUSY_SECONDS, IDLE_SECONDS) : IDLE_SECONDS);

function scheduleRefresh() {
  clearTimeout(refreshTimer);
  refreshTimer = null;
  refresher.nextAt = null;
  if (refresher.running || IDLE_SECONDS <= 0) return;
  if (Date.now() - lastViewerAt > VIEWER_GONE_MS) return; // resumes when a page asks for the state again
  // Counted from the last state written, by this refresh, the deep check or a phase run in a terminal.
  let written = 0;
  try { written = fs.statSync(STATUS_FILE).mtimeMs; } catch { /* no state yet */ }
  const last = Math.max(refresher.endedAt ? Date.parse(refresher.endedAt) : 0, written);
  const wait = Math.max(0, last + refreshEvery() * 1000 - Date.now());
  refresher.nextAt = new Date(Date.now() + wait).toISOString();
  refreshTimer = setTimeout(() => { refreshTimer = null; refreshNow('timer'); }, wait);
}

function refreshNow(reason) {
  clearTimeout(refreshTimer);
  refreshTimer = null;
  refresher.nextAt = null;
  // One refresh at a time (asked during one, it runs right after), and none during the deep check, which
  // writes the same file and leaves a fresh state behind.
  if (refresher.running || (jobRunning() && job.phase === 'Status')) { refresher.pending = true; return; }
  Object.assign(refresher, { running: true, pending: false, reason, startedAt: new Date().toISOString() });
  const tail = [];
  spawnPhase('Status', false, (line) => { tail.push(line); if (tail.length > 30) tail.shift(); }, (code) => {
    const problem = [...tail].reverse().find((l) => /error|fail|denied|expired|az login|AADSTS/i.test(l));
    Object.assign(refresher, { running: false, endedAt: new Date().toISOString(), ok: code === 0,
      error: code === 0 ? null : (problem || tail[tail.length - 1] || `exit code ${code}`) });
    if (refresher.pending) refreshNow('asked during the last refresh'); else scheduleRefresh();
  });
}

function watchArtifacts() {
  let timer = null;
  try {
    fs.watch(ARTIFACTS, { recursive: true }, () => {
      clearTimeout(timer);
      timer = setTimeout(() => { if (Date.now() - lastViewerAt <= VIEWER_GONE_MS) refreshNow('result files changed'); }, 3000);
    });
  } catch { /* no watcher: the timer still refreshes */ }
}

// A short fingerprint of a folder tree (names, sizes, dates): the page reloads itself when its own files change,
// and the results window updates when a result file changes.
function treeVersion(dirs, filter) {
  const hash = crypto.createHash('sha1');
  const walk = (dir) => {
    let entries;
    try { entries = fs.readdirSync(dir, { withFileTypes: true }); } catch { return; }
    for (const entry of entries) {
      const full = path.join(dir, entry.name);
      if (entry.isDirectory()) walk(full);
      else if (!filter || filter.test(entry.name)) {
        try { const s = fs.statSync(full); hash.update(`${full}|${s.size}|${s.mtimeMs}\n`); } catch { /* removed meanwhile */ }
      }
    }
  };
  dirs.forEach(walk);
  return hash.digest('hex').slice(0, 12);
}

const versionCache = {};
function cachedVersion(key, compute) {
  const hit = versionCache[key];
  if (hit && Date.now() - hit.at < 2000) return hit.value;
  versionCache[key] = { at: Date.now(), value: compute() };
  return versionCache[key].value;
}

function send(res, code, body, type = 'application/json; charset=utf-8') {
  res.writeHead(code, { 'Content-Type': type, 'Cache-Control': 'no-store', 'X-Content-Type-Options': 'nosniff' });
  res.end(typeof body === 'string' || Buffer.isBuffer(body) ? body : JSON.stringify(body));
}

// The last good state is kept: a file caught while being written never blanks the page.
let statusCache = { mtimeMs: 0, value: null };
function readStatus() {
  try {
    const { mtimeMs } = fs.statSync(STATUS_FILE);
    if (mtimeMs !== statusCache.mtimeMs) {
      const value = JSON.parse(fs.readFileSync(STATUS_FILE, 'utf8').replace(/^\uFEFF/, ''));
      statusCache = { mtimeMs, value };
    }
  } catch { /* missing or half-written: keep the last good state */ }
  if (!statusCache.value) return null;
  return { ...statusCache.value, writtenAt: new Date(statusCache.mtimeMs).toISOString(),
    ageSeconds: Math.round((Date.now() - Date.parse(statusCache.value.generatedAt)) / 1000) };
}

function listArtifacts(dir = ARTIFACTS, prefix = 'artifacts') {
  if (!fs.existsSync(dir)) return [];
  const out = [];
  for (const entry of fs.readdirSync(dir, { withFileTypes: true })) {
    const rel = `${prefix}/${entry.name}`;
    if (entry.isDirectory()) out.push(...listArtifacts(path.join(dir, entry.name), rel));
    else if (RESULT_FILE.test(entry.name)) out.push(rel);
  }
  return out;
}

const server = http.createServer((req, res) => {
  const url = new URL(req.url, `http://${req.headers.host}`);

  // Only same-origin calls may start a phase (protects against other web pages calling localhost).
  if (req.method === 'POST') {
    const origin = req.headers.origin;
    if (origin && origin !== `http://localhost:${PORT}` && origin !== `http://127.0.0.1:${PORT}`) return send(res, 403, { error: 'origin' });
  }

  if (url.pathname === '/api/status' && req.method === 'GET') {
    const viewerWasGone = Date.now() - lastViewerAt > VIEWER_GONE_MS;
    lastViewerAt = Date.now();
    if (viewerWasGone && !refresher.running && !refreshTimer && IDLE_SECONDS > 0) {
      const st = readStatus();
      if (!st || st.ageSeconds > IDLE_SECONDS) refreshNow('page opened'); else scheduleRefresh();
    }
    return send(res, 200, {
      status: readStatus(),
      job: job && { ...job, lines: undefined, running: job.endedAt === null },
      refresh: { ...refresher, everySeconds: refreshEvery(), idleSeconds: IDLE_SECONDS, busySeconds: BUSY_SECONDS },
      versions: {
        page: cachedVersion('page', () => treeVersion([PUBLIC, MEDIA])),
        artifacts: cachedVersion('artifacts', () => treeVersion([ARTIFACTS], RESULT_FILE)),
      },
    });
  }
  if (url.pathname === '/api/job' && req.method === 'GET') {
    return send(res, 200, job ? { ...job, running: job.endedAt === null } : null);
  }
  if (url.pathname === '/api/run' && req.method === 'POST') {
    const phase = url.searchParams.get('phase');
    if (!ALLOWED_PHASES.has(phase)) return send(res, 400, { error: 'phase' });
    const deep = url.searchParams.get('deep') === '1';
    // The light refresh runs in the background and never takes the action slot.
    if (phase === 'Status' && !deep) { refreshNow('Refresh button'); return send(res, 202, { started: 'refresh' }); }
    const started = runPhase(phase, deep);
    return send(res, started ? 202 : 409, started ? { started: phase } : { error: 'busy', phase: job.phase });
  }
  if (url.pathname === '/api/artifacts' && req.method === 'GET') {
    return send(res, 200, listArtifacts());
  }
  if (url.pathname === '/api/artifact' && req.method === 'GET') {
    const rel = url.searchParams.get('path') || '';
    const full = path.resolve(ROOT, rel);
    if (!full.startsWith(ARTIFACTS + path.sep) || !fs.existsSync(full) || fs.statSync(full).isDirectory()) return send(res, 404, { error: 'not found' });
    return send(res, 200, fs.readFileSync(full), 'text/plain; charset=utf-8');
  }

  // The README banner and diagrams, shared with the docs (read only).
  if (url.pathname.startsWith('/media/') && req.method === 'GET') {
    const media = path.join(ROOT, 'docs', 'media');
    const full = path.resolve(media, '.' + url.pathname.slice('/media'.length));
    if (!full.startsWith(media + path.sep) || !fs.existsSync(full) || fs.statSync(full).isDirectory()) return send(res, 404, 'Not found', 'text/plain');
    return send(res, 200, fs.readFileSync(full), TYPES[path.extname(full)] || 'application/octet-stream');
  }

  const file = path.resolve(PUBLIC, '.' + (url.pathname === '/' ? '/index.html' : url.pathname));
  if (!file.startsWith(PUBLIC + path.sep) || !fs.existsSync(file) || fs.statSync(file).isDirectory()) return send(res, 404, 'Not found', 'text/plain');
  return send(res, 200, fs.readFileSync(file), TYPES[path.extname(file)] || 'application/octet-stream');
});

server.listen(PORT, '127.0.0.1', () => {
  console.log(`Cockpit: http://localhost:${PORT}  (presentation: http://localhost:${PORT}/?mode=present)`);
  watchArtifacts();
  if (IDLE_SECONDS > 0) refreshNow('cockpit started');
});
