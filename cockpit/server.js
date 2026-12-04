// Demo cockpit: a local page that follows the demo. No dependency, localhost only.
// It reads .state/status.json (written by `demo.ps1 -Phase Status`) and can run a few demo phases.
'use strict';

const http = require('node:http');
const fs = require('node:fs');
const path = require('node:path');
const { spawn } = require('node:child_process');

const PORT = Number(process.env.COCKPIT_PORT || 8080);
const ROOT = path.resolve(__dirname, '..');
const PUBLIC = path.join(__dirname, 'public');
const STATUS_FILE = path.join(ROOT, '.state', 'status.json');
const ARTIFACTS = path.join(ROOT, 'artifacts');
const AUTO_REFRESH_SECONDS = Number(process.env.COCKPIT_REFRESH_SECONDS || 60);
const ALLOWED_PHASES = new Set(['Status', 'Start', 'Stop', 'Reset', 'Source', 'App', 'Appliance',
  'Prepare', 'Freeze', 'Backup', 'Restore', 'Cutover', 'Validation', 'Evidence']);
const TYPES = { '.html': 'text/html; charset=utf-8', '.js': 'text/javascript; charset=utf-8', '.css': 'text/css; charset=utf-8', '.svg': 'image/svg+xml', '.jpg': 'image/jpeg', '.png': 'image/png' };

let job = null; // { phase, deep, startedAt, endedAt, exitCode, lines[] }

function runPhase(phase, deep) {
  if (job && job.endedAt === null) return false;
  const args = ['-NoProfile', '-File', path.join(ROOT, 'scripts', 'demo.ps1'), '-Phase', phase];
  if (deep) args.push('-Deep');
  const current = { phase, deep: Boolean(deep), startedAt: new Date().toISOString(), endedAt: null, exitCode: null, lines: [] };
  job = current;
  const child = spawn('pwsh', args, { cwd: ROOT, windowsHide: true, env: { ...process.env, NO_COLOR: '1' } });
  const collect = (chunk) => {
    for (const line of chunk.toString('utf8').split(/\r?\n/)) {
      const clean = line.replace(/\x1b\[[0-9;]*[A-Za-z]/g, '').trimEnd();
      if (clean) current.lines.push(clean);
    }
    if (current.lines.length > 400) current.lines.splice(0, current.lines.length - 400);
  };
  child.stdout.on('data', collect);
  child.stderr.on('data', collect);
  child.on('close', (code) => { current.exitCode = code; current.endedAt = new Date().toISOString(); });
  child.on('error', (err) => { current.lines.push(String(err)); current.exitCode = -1; current.endedAt = new Date().toISOString(); });
  return true;
}

function send(res, code, body, type = 'application/json; charset=utf-8') {
  res.writeHead(code, { 'Content-Type': type, 'Cache-Control': 'no-store', 'X-Content-Type-Options': 'nosniff' });
  res.end(typeof body === 'string' || Buffer.isBuffer(body) ? body : JSON.stringify(body));
}

function readStatus() {
  try {
    const raw = fs.readFileSync(STATUS_FILE, 'utf8').replace(/^\uFEFF/, '');
    const status = JSON.parse(raw);
    status.ageSeconds = Math.round((Date.now() - Date.parse(status.generatedAt)) / 1000);
    return status;
  } catch {
    return null;
  }
}

function listArtifacts(dir = ARTIFACTS, prefix = 'artifacts') {
  if (!fs.existsSync(dir)) return [];
  const out = [];
  for (const entry of fs.readdirSync(dir, { withFileTypes: true })) {
    const rel = `${prefix}/${entry.name}`;
    if (entry.isDirectory()) out.push(...listArtifacts(path.join(dir, entry.name), rel));
    else if (/\.(md|json|txt|html)$/i.test(entry.name)) out.push(rel);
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
    return send(res, 200, { status: readStatus(), job: job && { ...job, lines: undefined, running: job.endedAt === null } });
  }
  if (url.pathname === '/api/job' && req.method === 'GET') {
    return send(res, 200, job ? { ...job, running: job.endedAt === null } : null);
  }
  if (url.pathname === '/api/run' && req.method === 'POST') {
    const phase = url.searchParams.get('phase');
    if (!ALLOWED_PHASES.has(phase)) return send(res, 400, { error: 'phase' });
    const started = runPhase(phase, url.searchParams.get('deep') === '1');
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
  if (AUTO_REFRESH_SECONDS > 0) {
    runPhase('Status', false);
    setInterval(() => runPhase('Status', false), AUTO_REFRESH_SECONDS * 1000);
  }
});
