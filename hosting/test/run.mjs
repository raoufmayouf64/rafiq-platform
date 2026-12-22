// Fixture tests for the action page, run against the real page in a real
// Chrome, with the Firebase Auth SDK replaced by test/stub-firebase.mjs.
//
// The action URL in the email template is project-wide: one wrong state and
// every reset and verification link in the project lands on it. So each mode
// and each failure the page can meet is checked here first, and a screenshot of
// the state is written out so the page can be looked at, not only asserted on.
//
//   node hosting/test/run.mjs [outDir]
import http from 'node:http';
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import puppeteer from 'puppeteer-core';

const here = path.dirname(fileURLToPath(import.meta.url));
const root = path.resolve(here, '..');
const outDir = process.argv[2] || '/downloads/rafiq-handler';
// A deployed base (https://host/project/) runs the same cases against the real
// hosted files instead of the working copy, so what shipped is what is tested.
const remote = (process.argv[3] || process.env.REMOTE || '').replace(/\/?$/, '/');
fs.mkdirSync(outDir, { recursive: true });

const stub = fs.readFileSync(path.join(here, 'stub-firebase.mjs'), 'utf8');
const types = { '.html': 'text/html; charset=utf-8', '.png': 'image/png', '.json': 'application/json' };

const local = http.createServer((req, res) => {
  const rel = decodeURIComponent(req.url.split('?')[0]).replace(/^\/+/, '') || 'index.html';
  const file = path.join(root, rel);
  if (!file.startsWith(root) || !fs.existsSync(file) || fs.statSync(file).isDirectory()) {
    res.writeHead(404); res.end('not found'); return;
  }
  res.writeHead(200, { 'content-type': types[path.extname(file)] || 'application/octet-stream' });
  res.end(fs.readFileSync(file));
});
if (!remote) await new Promise((r) => local.listen(8787, '127.0.0.1', r));

const browser = await puppeteer.launch({
  executablePath: '/usr/bin/google-chrome',
  headless: 'new',
  args: ['--no-sandbox', '--disable-dev-shm-usage', '--font-render-hinting=none'],
});

const results = [];
const siteBase = remote || 'http://127.0.0.1:8787/';
const url = (q) => `${siteBase}action.html?${q}`;

async function open(query) {
  const page = await browser.newPage();
  await page.setViewport({ width: 420, height: 900, deviceScaleFactor: 2 });
  await page.setRequestInterception(true);
  page.on('request', (req) => {
    const u = req.url();
    if (u.startsWith('https://www.gstatic.com/firebasejs/')) {
      // A module is fetched in CORS mode, so the stub must answer with the
      // header a CDN would send or the import is refused before it runs.
      req.respond({
        status: 200,
        contentType: 'application/javascript',
        headers: { 'access-control-allow-origin': '*' },
        body: stub,
      });
      return;
    }
    if (u.startsWith('http://127.0.0.1:8787/') || (remote && u.startsWith(remote))) { req.continue(); return; }
    // Everything else (the web font) is optional: a slow or missing font must
    // not decide whether a test passes.
    req.abort();
  });
  page.on('pageerror', (e) => console.log('  page error:', e.message));
  page.on('console', (m) => { if (m.type() === 'error') console.log('  console:', m.text()); });
  await page.goto(url(query), { waitUntil: 'domcontentloaded' });
  return page;
}

async function visible(page, id) {
  return page.evaluate((i) => {
    const el = document.getElementById(i);
    return !!el && !el.classList.contains('hide') && el.offsetParent !== null;
  }, id);
}

async function text(page, id) {
  return page.evaluate((i) => (document.getElementById(i) || {}).textContent?.trim() || '', id);
}

async function caseRun(name, query, check, act) {
  const page = await open(query);
  try {
    await page.waitForFunction(() => !document.getElementById('s-loading') || document.getElementById('s-loading').classList.contains('hide'), { timeout: 8000 }).catch(() => {});
    if (act) await act(page);
    const problems = await check(page);
    await page.screenshot({ path: path.join(outDir, `${name}.png`), fullPage: true });
    results.push({ name, ok: problems.length === 0, problems });
  } catch (e) {
    results.push({ name, ok: false, problems: ['threw: ' + e.message] });
    try { await page.screenshot({ path: path.join(outDir, `${name}.png`), fullPage: true }); } catch (_) {}
  } finally {
    await page.close();
  }
}

const base = 'oobCode=TEST-CODE&apiKey=FAKE-KEY';

await caseRun('reset-valid', `mode=resetPassword&${base}&__stub=ok`, async (p) => {
  const problems = [];
  if (!(await visible(p, 's-reset'))) problems.push('the reset form is not shown');
  const who = await text(p, 'reset-email');
  if (!who.includes('student@univ-msila.dz')) problems.push('the account address is not shown: ' + who);
  return problems;
});

await caseRun('reset-saved', `mode=resetPassword&${base}&__stub=ok`, async (p) => {
  const problems = [];
  await p.type('#p1', 'longenough1');
  await p.type('#p2', 'longenough1');
  await p.click('#reset-go');
  await p.waitForFunction(() => !document.getElementById('s-done').classList.contains('hide'), { timeout: 5000 }).catch(() => {});
  if (!(await visible(p, 's-done'))) problems.push('the confirmation is not shown after saving');
  return problems;
});

await caseRun('reset-short-password', `mode=resetPassword&${base}&__stub=ok`, async (p) => {
  const problems = [];
  await p.type('#p1', 'short');
  await p.type('#p2', 'short');
  await p.click('#reset-go');
  await new Promise((r) => setTimeout(r, 300));
  const err = await text(p, 'reset-error');
  if (!err.includes('8 أحرف')) problems.push('short password is not refused in Arabic: ' + err);
  if (!(await visible(p, 's-reset'))) problems.push('the form was left for a wrong state');
  return problems;
});

await caseRun('reset-mismatch', `mode=resetPassword&${base}&__stub=ok`, async (p) => {
  const problems = [];
  await p.type('#p1', 'longenough1');
  await p.type('#p2', 'longenough2');
  await p.click('#reset-go');
  await new Promise((r) => setTimeout(r, 300));
  const err = await text(p, 'reset-error');
  if (!err.includes('غير متطابقتين')) problems.push('mismatch is not refused: ' + err);
  return problems;
});

await caseRun('reset-refused-by-server', `mode=resetPassword&${base}&__stub=weak`, async (p) => {
  const problems = [];
  await p.type('#p1', 'longenough1');
  await p.type('#p2', 'longenough1');
  await p.click('#reset-go');
  await new Promise((r) => setTimeout(r, 500));
  const err = await text(p, 'reset-error');
  if (!err.includes('ضعيفة')) problems.push('a server refusal is not shown: ' + err);
  if (!(await visible(p, 's-reset'))) problems.push('the form disappeared on a refusal');
  return problems;
});

await caseRun('reset-expired', `mode=resetPassword&${base}&__stub=expired`, async (p) => {
  const problems = [];
  if (!(await visible(p, 's-dead'))) problems.push('an expired code does not reach the dead-link state');
  const title = await text(p, 'dead-title');
  if (!title.includes('انتهت صلاحية')) problems.push('expired wording missing: ' + title);
  return problems;
});

await caseRun('reset-invalid', `mode=resetPassword&${base}&__stub=invalid`, async (p) => {
  const problems = [];
  if (!(await visible(p, 's-dead'))) problems.push('an invalid code does not reach the dead-link state');
  return problems;
});

await caseRun('verify-email', `mode=verifyEmail&${base}&__stub=ok`, async (p) => {
  const problems = [];
  if (!(await visible(p, 's-verified'))) problems.push('a valid verification code does not confirm');
  return problems;
});

await caseRun('verify-email-expired', `mode=verifyEmail&${base}&__stub=expired`, async (p) => {
  const problems = [];
  if (!(await visible(p, 's-dead'))) problems.push('an expired verification code is not refused');
  return problems;
});

await caseRun('recover-email', `mode=recoverEmail&${base}&__stub=ok`, async (p) => {
  const problems = [];
  if (!(await visible(p, 's-recovered'))) problems.push('a valid recovery code does not restore');
  const who = await text(p, 'recovered-email');
  if (!who.includes('old.address@univ-msila.dz')) problems.push('the restored address is not shown: ' + who);
  return problems;
});

await caseRun('no-code', `mode=resetPassword&apiKey=FAKE-KEY&__stub=ok`, async (p) => {
  const problems = [];
  if (!(await visible(p, 's-dead'))) problems.push('a link with no code does not say so');
  return problems;
});

await caseRun('unknown-mode', `mode=signIn&${base}&__stub=ok`, async (p) => {
  const problems = [];
  if (!(await visible(p, 's-dead'))) problems.push('an unknown mode does not say so');
  return problems;
});

await browser.close();
if (!remote) local.close();

let failed = 0;
for (const r of results) {
  console.log(`${r.ok ? 'ok  ' : 'FAIL'}  ${r.name}${r.ok ? '' : '  -> ' + r.problems.join('; ')}`);
  if (!r.ok) failed++;
}
console.log(`\n${results.length - failed}/${results.length} fixture cases passed; screenshots in ${outDir}`);
process.exit(failed ? 1 : 0);
