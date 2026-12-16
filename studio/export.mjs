#!/usr/bin/env node
// Exports the set by driving the studio in headless Chrome, so the files are
// made by exactly the code the page's own buttons run. No dependencies: node's
// built-in WebSocket and fetch talk to Chrome's debugging port.
//
//   node export.mjs                 # every preset, both languages
//   node export.mjs iphone en       # one preset, one language
import { spawn } from 'node:child_process';
import { mkdirSync, writeFileSync } from 'node:fs';
import { join, dirname } from 'node:path';
import { fileURLToPath, pathToFileURL } from 'node:url';

const here = dirname(fileURLToPath(import.meta.url));
const outRoot = join(here, '..', 'store');
const PORT = 9333;

const [onlyPreset, onlyLang] = process.argv.slice(2);

const sleep = (ms) => new Promise((r) => setTimeout(r, ms));
const sleep0 = sleep;

// a crashed run leaves Chrome holding the debug port with a stale page, which
// then serves the old compose.js to the next run
try {
  (await import('node:child_process')).execSync('pkill -f studio-chrome || true');
} catch {}
await sleep0(600);

const chrome = spawn(
  'google-chrome',
  [
    '--headless=new',
    '--no-sandbox',
    '--disable-gpu',
    '--hide-scrollbars',
    `--remote-debugging-port=${PORT}`,
    '--window-size=1600,1400',
    '--user-data-dir=/tmp/studio-chrome',
    pathToFileURL(join(here, 'index.html')).href,
  ],
  { stdio: 'ignore' },
);



async function target() {
  for (let i = 0; i < 60; i++) {
    try {
      const list = await (await fetch(`http://127.0.0.1:${PORT}/json/list`)).json();
      const page = list.find((t) => t.type === 'page' && t.url.startsWith('file:'));
      if (page) return page.webSocketDebuggerUrl;
    } catch {}
    await sleep(300);
  }
  throw new Error('chrome did not expose a page');
}

let id = 0;
function client(ws) {
  const waiting = new Map();
  ws.addEventListener('message', (ev) => {
    const msg = JSON.parse(ev.data);
    if (msg.id && waiting.has(msg.id)) {
      waiting.get(msg.id)(msg);
      waiting.delete(msg.id);
    }
  });
  return (method, params) =>
    new Promise((resolve) => {
      const myId = ++id;
      waiting.set(myId, resolve);
      ws.send(JSON.stringify({ id: myId, method, params: params || {} }));
    });
}

async function evaluate(send, expression) {
  const res = await send('Runtime.evaluate', {
    expression,
    awaitPromise: true,
    returnByValue: true,
    timeout: 120000,
  });
  if (res.result && res.result.exceptionDetails) {
    throw new Error(JSON.stringify(res.result.exceptionDetails).slice(0, 400));
  }
  return res.result.result.value;
}

process.on('exit', () => { try { chrome.kill('SIGKILL'); } catch {} });
process.on('uncaughtException', (e) => { console.error(e); try { chrome.kill('SIGKILL'); } catch {} process.exit(1); });

const url = await target();
const ws = new WebSocket(url);
await new Promise((r) => ws.addEventListener('open', r));
const send = client(ws);

for (let i = 0; i < 80; i++) {
  const ready = await evaluate(send, 'Boolean(window.studioAPI)');
  if (ready) break;
  await sleep(250);
}

const presets = await evaluate(send, 'window.studioAPI.presetList()');
const flagged = await evaluate(send, 'window.studioAPI.flagReport()');
const bad = flagged.filter((f) => f.en.length || f.ar.length);
if (bad.length) {
  console.error('refusing to export: pricing word in a caption', JSON.stringify(bad));
  chrome.kill();
  process.exit(2);
}

let wrote = 0;
for (const p of presets) {
  if (onlyPreset && p.id !== onlyPreset) continue;
  for (const lang of ['en', 'ar']) {
    if (onlyLang && lang !== onlyLang) continue;
    const dir = join(outRoot, p.id, lang);
    mkdirSync(dir, { recursive: true });
    if (!p.screenSet) {
      // one image, not a set
      const files = await evaluate(
        send,
        `window.studioAPI.exportPreset(${JSON.stringify(p.id)},${JSON.stringify(lang)})`,
      );
      for (const f of files) {
        writeFileSync(join(dir, f.name), Buffer.from(f.base64, 'base64'));
        wrote += 1;
        process.stdout.write(`${p.id}/${lang}/${f.name}\n`);
      }
      continue;
    }
    // the preset decides its own list: a shot can be left out of one set
    const shots = await evaluate(
      send,
      `window.studioAPI.shotList(${JSON.stringify(p.id)})`,
    );
    for (const shotId of shots) {
      const { name, base64 } = await evaluate(
        send,
        `window.studioAPI.exportShot(${JSON.stringify(p.id)},${JSON.stringify(lang)},${JSON.stringify(shotId)})`,
      );
      writeFileSync(join(dir, name), Buffer.from(base64, 'base64'));
      wrote += 1;
      process.stdout.write(`${p.id}/${lang}/${name}\n`);
    }
  }
}

console.log(`wrote ${wrote} files under store/`);
ws.close();
chrome.kill();
