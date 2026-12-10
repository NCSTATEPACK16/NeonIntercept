#!/usr/bin/env node
// NEON INTERCEPT web smoke test (verify gate G6).
//
// Serves the Godot web export with correct MIME types and the same COOP/COEP headers as
// netlify.toml, opens it in headless Chromium, and drives it through the WebHooks contract:
//   window.__NEON_READY  (bool)    set by WebHooks.mark_ready() once Main is running
//   window.__NEON_STATE  (string)  "TITLE" | "PLAYING" | "DRAFT" | "GAME_OVER" | "VICTORY"
//   window.__NEON_SHOTS  (number)  interceptors fired; checked when the game defines it
// Contexts: "touch" (iPad-like 1180x820, real touch events) and "mouse" (desktop 1440x900).
// The page is loaded with ?autotest=1 so the game can skip first-run panels and interstitials.
// Fails on page errors, Godot script errors in the console, blank frames, or stuck states.
// Prints "SMOKE PASS ..." (exit 0) or "SMOKE FAIL: <reason>" (exit 1).
//
//   node tools/web/smoke.mjs --dir build/web --out build/qa/web [--timeout 120000] [--contexts touch,mouse]

import http from 'node:http';
import fs from 'node:fs';
import path from 'node:path';
import { chromium } from 'playwright';

const args = parseArgs(process.argv.slice(2));
const DIR = path.resolve(args.dir ?? 'build/web');
const OUT = path.resolve(args.out ?? 'build/qa/web');
const READY_TIMEOUT = Number(args.timeout ?? 120000);
const CONTEXTS = String(args.contexts ?? 'touch,mouse').split(',').map((s) => s.trim()).filter(Boolean);

const MIME = {
  '.html': 'text/html; charset=utf-8', '.js': 'text/javascript; charset=utf-8', '.mjs': 'text/javascript; charset=utf-8',
  '.wasm': 'application/wasm', '.pck': 'application/octet-stream', '.png': 'image/png', '.svg': 'image/svg+xml',
  '.ico': 'image/x-icon', '.json': 'application/json', '.webmanifest': 'application/manifest+json',
  '.css': 'text/css; charset=utf-8', '.txt': 'text/plain; charset=utf-8',
};
// Console lines that mean the game is broken. Godot routes printerr()/push_error() to console.error.
const BAD_CONSOLE = /SCRIPT ERROR|Parse Error|USER ERROR|SHADER ERROR|^ERROR:|\sERROR:|Uncaught|RuntimeError|Aborted\(|doesn't support sample playback|WebGL2? (is )?not supported|CONTEXT_LOST/;
// Browser noise that is not the game's fault.
const ALLOWED_CONSOLE = /favicon\.ico|GPU stall due to ReadPixels|Automatic fallback to software WebGL/;

function parseArgs(argv) {
  const out = {};
  for (let i = 0; i < argv.length; i++) {
    const a = argv[i];
    if (!a.startsWith('--')) continue;
    const eq = a.indexOf('=');
    if (eq > 0) out[a.slice(2, eq)] = a.slice(eq + 1);
    else if (i + 1 < argv.length && !argv[i + 1].startsWith('--')) out[a.slice(2)] = argv[++i];
    else out[a.slice(2)] = true;
  }
  return out;
}

function fail(reason, extra = []) {
  console.log(`SMOKE FAIL: ${reason}`);
  for (const line of extra.slice(-15)) console.log(`  | ${line}`);
  process.exit(1);
}

function serve(root) {
  const server = http.createServer((req, res) => {
    const urlPath = decodeURIComponent((req.url ?? '/').split('?')[0]);
    if (urlPath === '/favicon.ico') { res.writeHead(204); res.end(); return; }
    const rel = urlPath === '/' ? 'index.html' : urlPath.replace(/^\/+/, '');
    const file = path.resolve(root, rel);
    if (!file.startsWith(root + path.sep) && file !== root) { res.writeHead(403); res.end(); return; }
    fs.readFile(file, (err, body) => {
      if (err) { res.writeHead(404); res.end('not found'); return; }
      res.writeHead(200, {
        'Content-Type': MIME[path.extname(file).toLowerCase()] ?? 'application/octet-stream',
        'Cross-Origin-Opener-Policy': 'same-origin',
        'Cross-Origin-Embedder-Policy': 'require-corp',
        'Cross-Origin-Resource-Policy': 'same-origin',
        'Cache-Control': 'no-store',
      });
      res.end(body);
    });
  });
  return new Promise((resolve) => server.listen(0, '127.0.0.1', () => resolve(server)));
}

async function imageStats(browser, png) {
  const page = await browser.newPage();
  try {
    return await page.evaluate(async (src) => {
      const img = new Image();
      img.src = src;
      await img.decode();
      const w = 96, h = 72;
      const c = document.createElement('canvas');
      c.width = w; c.height = h;
      const g = c.getContext('2d');
      g.drawImage(img, 0, 0, w, h);
      const d = g.getImageData(0, 0, w, h).data;
      let sum = 0, sum2 = 0;
      for (let i = 0; i < d.length; i += 4) {
        const l = (0.2126 * d[i] + 0.7152 * d[i + 1] + 0.0722 * d[i + 2]) / 255;
        sum += l; sum2 += l * l;
      }
      const n = w * h, mean = sum / n;
      return { mean, std: Math.sqrt(Math.max(sum2 / n - mean * mean, 0)) };
    }, `data:image/png;base64,${png.toString('base64')}`);
  } finally {
    await page.close();
  }
}

async function runContext(browser, baseUrl, kind) {
  const touch = kind === 'touch';
  const viewport = touch ? { width: 1180, height: 820 } : { width: 1440, height: 900 };
  const context = await browser.newContext({ viewport, hasTouch: touch, isMobile: false, deviceScaleFactor: 1 });
  const page = await context.newPage();
  const consoleLines = [];
  const problems = [];
  page.on('console', (msg) => {
    const line = `[${msg.type()}] ${msg.text()}`;
    consoleLines.push(line);
    if (ALLOWED_CONSOLE.test(line)) return;
    if (msg.type() === 'error' || BAD_CONSOLE.test(msg.text())) problems.push(line);
  });
  page.on('pageerror', (err) => problems.push(`[pageerror] ${err.message}`));
  page.on('requestfailed', (r) => {
    if (r.url().startsWith(baseUrl) && !r.url().endsWith('favicon.ico')) problems.push(`[requestfailed] ${r.url()} ${r.failure()?.errorText ?? ''}`);
  });

  const at = async (fx, fy) => {
    const x = Math.round(viewport.width * fx), y = Math.round(viewport.height * fy);
    if (touch) await page.touchscreen.tap(x, y);
    else await page.mouse.click(x, y);
  };
  const state = () => page.evaluate(() => window.__NEON_STATE ?? null);
  const dump = () => fs.writeFileSync(path.join(OUT, `${kind}.console.log`), consoleLines.join('\n') + '\n');

  try {
    await page.goto(`${baseUrl}?autotest=1`, { waitUntil: 'load' });
    try {
      await page.waitForFunction(() => window.__NEON_READY === true, null, { timeout: READY_TIMEOUT });
    } catch {
      dump();
      fail(`[${kind}] window.__NEON_READY never became true within ${READY_TIMEOUT} ms`, consoleLines);
    }
    let s = await state();
    if (s === 'TITLE') {
      await at(0.5, 0.55);
      const started = await page
        .waitForFunction(() => window.__NEON_STATE === 'PLAYING', null, { timeout: 20000 })
        .then(() => true, () => false);
      s = await state();
      if (!started) { dump(); fail(`[${kind}] tapped TITLE but state is ${JSON.stringify(s)}`, consoleLines); }
    }
    if (s !== 'PLAYING') { dump(); fail(`[${kind}] expected state PLAYING, got ${JSON.stringify(s)}`, consoleLines); }

    const shotsBefore = await page.evaluate(() => (typeof window.__NEON_SHOTS === 'number' ? window.__NEON_SHOTS : null));
    for (const [fx, fy] of [[0.25, 0.3], [0.5, 0.25], [0.75, 0.3]]) {
      await at(fx, fy);
      await page.waitForTimeout(250);
    }
    await page.waitForTimeout(1500);
    const shotsAfter = await page.evaluate(() => (typeof window.__NEON_SHOTS === 'number' ? window.__NEON_SHOTS : null));
    let shotNote = 'shots=n/a';
    if (shotsBefore !== null && shotsAfter !== null) {
      const fired = shotsAfter - shotsBefore;
      shotNote = `shots=${fired}`;
      if (fired !== 3) { dump(); fail(`[${kind}] 3 taps should fire exactly 3 shots, fired ${fired}`, consoleLines); }
    }

    fs.mkdirSync(OUT, { recursive: true });
    const png = await page.screenshot({ path: path.join(OUT, `${kind}.png`) });
    const stats = await imageStats(browser, png);
    dump();
    if (stats.std < 0.004) fail(`[${kind}] screenshot looks blank (luma std ${stats.std.toFixed(4)})`, consoleLines);
    if (problems.length) fail(`[${kind}] ${problems.length} console/page problem(s): ${problems[0]}`, problems);
    return `${kind}: state=${s} ${shotNote} luma=${stats.mean.toFixed(3)}/${stats.std.toFixed(3)}`;
  } finally {
    await context.close();
  }
}

async function main() {
  if (!fs.existsSync(path.join(DIR, 'index.html'))) fail(`no index.html in ${DIR} (run the web export first)`);
  fs.mkdirSync(OUT, { recursive: true });
  const server = await serve(DIR);
  const baseUrl = `http://127.0.0.1:${server.address().port}/`;
  const browser = await chromium.launch({
    headless: true,
    args: ['--use-angle=swiftshader', '--enable-unsafe-swiftshader', '--ignore-gpu-blocklist'],
  });
  try {
    const notes = [];
    for (const kind of CONTEXTS) notes.push(await runContext(browser, baseUrl, kind));
    // Keep the historical name the session docs refer to.
    const first = path.join(OUT, `${CONTEXTS[0]}.png`);
    if (fs.existsSync(first)) fs.copyFileSync(first, path.join(OUT, 'smoke.png'));
    console.log(`SMOKE PASS ${notes.join(' | ')}`);
  } finally {
    await browser.close();
    server.close();
  }
}

main().catch((err) => fail(err?.stack ?? String(err)));
