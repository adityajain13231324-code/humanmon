// Opens each owner sprite-studio page in headless Chrome and saves every exported sheet PNG.
// usage: node export_models.mjs <out dir> <html files...>
import { spawn } from 'node:child_process';
import fs from 'node:fs';
import path from 'node:path';
import { pathToFileURL } from 'node:url';

const CHROME = 'C:/Program Files/Google/Chrome/Application/chrome.exe';
const [outDir, ...files] = process.argv.slice(2);
fs.mkdirSync(outDir, { recursive: true });
const prof = path.join(outDir, '..', 'chrome-profile');
const port = 9333;
const chrome = spawn(CHROME, ['--headless=new', `--remote-debugging-port=${port}`, `--user-data-dir=${prof}`,
  '--disable-gpu', '--no-first-run', '--no-default-browser-check', 'about:blank'], { stdio: 'ignore' });
const sleep = ms => new Promise(r => setTimeout(r, ms));

let targets = null;
for (let i = 0; i < 50 && !targets; i++) {
  try { targets = await (await fetch(`http://127.0.0.1:${port}/json/list`)).json(); } catch { await sleep(200); }
}
const page = targets.find(t => t.type === 'page');
const ws = new WebSocket(page.webSocketDebuggerUrl);
await new Promise(r => ws.addEventListener('open', r));
let id = 0; const pending = new Map(); const waiters = [];
ws.addEventListener('message', ev => {
  const m = JSON.parse(ev.data);
  if (m.id && pending.has(m.id)) { pending.get(m.id)(m); pending.delete(m.id); }
  if (m.method) waiters.filter(w => w.method === m.method).forEach(w => { w.resolve(m); waiters.splice(waiters.indexOf(w), 1); });
});
const send = (method, params = {}) => new Promise(r => { const i = ++id; pending.set(i, r); ws.send(JSON.stringify({ id: i, method, params })); });
const once = method => new Promise(resolve => waiters.push({ method, resolve }));
await send('Page.enable');
await send('Runtime.enable');

const GRAB = `(async () => {
  const out = [];
  HTMLAnchorElement.prototype.click = function () {
    if (this.download && this.href.startsWith('data:image/png')) out.push({ name: this.download, url: this.href });
  };
  const sleep = ms => new Promise(r => setTimeout(r, ms));
  await sleep(800);
  const master = document.getElementById('expMasterPng');
  if (master) {
    const pals = [...document.querySelectorAll('[data-palette]')];
    const keys = [...new Set(pals.map(b => b.dataset.palette))];
    if (!keys.length) { master.click(); }
    for (const k of keys) {
      pals.find(p => p.dataset.palette === k).click();
      await sleep(500);
      master.click();
      await sleep(100);
    }
  } else {
    for (const card of document.querySelectorAll('.btn-png')) {
      const root = card.closest('.hero-card') || card.parentElement.closest('[class*=card]') || document;
      const row = root.querySelector('.pal-row');
      const btns = row ? [...row.querySelectorAll('.btn')] : [null];
      for (const b of btns) {
        if (b) b.click();
        await sleep(400);
        card.click();
        await sleep(100);
      }
    }
  }
  return JSON.stringify(out);
})()`;

for (const f of files) {
  const loaded = once('Page.loadEventFired');
  await send('Page.navigate', { url: pathToFileURL(path.resolve(f)).href });
  await loaded;
  const r = await send('Runtime.evaluate', { expression: GRAB, awaitPromise: true, returnByValue: true });
  const list = JSON.parse(r.result?.result?.value || '[]');
  for (const { name, url } of list) {
    fs.writeFileSync(path.join(outDir, name), Buffer.from(url.split(',')[1], 'base64'));
  }
  console.log(path.basename(f), '->', list.map(x => x.name).join(', ') || '(nothing)');
}
ws.close();
chrome.kill();
