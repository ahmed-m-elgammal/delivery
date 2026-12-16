import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { test } from 'node:test';

// The three files that keep the admin console out of a crawler's index and out
// of someone else's iframe. Nothing in the build fails when one of them goes
// missing or loses a line, and a missing header is invisible until someone
// looks, so they are read here as text and checked line by line.
const read = (path: string) => readFileSync(new URL(`../public/${path}`, import.meta.url), 'utf8');

type Rule = { pattern: string; headers: Record<string, string> };

function rules(text: string): Rule[] {
  const out: Rule[] = [];
  for (const raw of text.split('\n')) {
    const line = raw.replace(/\s+$/, '');
    if (line.trim() === '' || line.trim().startsWith('#')) continue;
    if (!/^\s/.test(line)) {
      out.push({ pattern: line.trim(), headers: {} });
      continue;
    }
    const header = /^\s+([A-Za-z-]+):\s*(.+)$/.exec(line);
    assert.ok(header, `a header line must read "name: value", got ${JSON.stringify(raw)}`);
    assert.ok(out.length > 0, 'a header line has to follow a path rule');
    out[out.length - 1].headers[header[1].toLowerCase()] = header[2].trim();
  }
  return out;
}

const headers = rules(read('_headers'));
const root = headers.find((rule) => rule.pattern === '/*')?.headers ?? {};

test('the catch-all rule carries every header the console needs', () => {
  assert.ok(Object.keys(root).length > 0, '_headers has no /* rule, so no response carries anything');
  assert.equal(root['x-content-type-options'], 'nosniff');
  assert.equal(root['referrer-policy'], 'strict-origin-when-cross-origin');
  assert.equal(root['x-frame-options'], 'DENY');
  assert.match(root['strict-transport-security'] ?? '', /max-age=31536000/);
  assert.match(root['content-security-policy'] ?? '', /frame-ancestors 'none'/);
  assert.match(root['x-robots-tag'] ?? '', /noindex/);
});

test('the permissions policy leaves the map pin picker its location', () => {
  // usePinPicker asks the browser for the vendor's position. A policy that
  // switches geolocation off would make that button do nothing, and nothing
  // else in the build would say so.
  const policy = root['permissions-policy'] ?? '';
  assert.match(policy, /geolocation=\(self\)/);
  for (const feature of ['camera', 'microphone', 'payment', 'usb']) {
    assert.match(policy, new RegExp(`${feature}=\\(\\)`), `${feature} should be off: no screen asks for it`);
  }
});

test('the only CSP directive is frame-ancestors', () => {
  // A full policy belongs here only once it has been proved against a real
  // build: the export carries inline scripts and the map builds worker URLs at
  // runtime. Until then this keeps an untested script-src out of the console.
  const csp = root['content-security-policy'] ?? '';
  const directives = csp.split(';').map((part) => part.trim()).filter(Boolean);
  assert.deepEqual(
    directives.map((part) => part.split(/\s+/)[0]),
    ['frame-ancestors'],
    'a policy with more than frame-ancestors has to be proved against a real build first',
  );
});

test('robots.txt disallows everything, for every crawler', () => {
  const robots = read('robots.txt');
  assert.match(robots, /^User-agent: \*$/m);
  assert.match(robots, /^Disallow: \/$/m);
  assert.ok(!/^Allow:/m.test(robots), 'nothing on this host is allowed to a crawler');
});

test('the layout asks for noindex too, for a crawler that reads only the page', () => {
  const layout = readFileSync(new URL('../src/app/layout.tsx', import.meta.url), 'utf8');
  assert.match(layout, /robots:\s*\{[^}]*index:\s*false/, 'the root layout has to keep its robots noindex');
});
