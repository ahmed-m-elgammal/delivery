import assert from 'node:assert/strict';
import { existsSync, readFileSync } from 'node:fs';
import { test } from 'node:test';
import { arPwa } from '../src/i18n/ar-pwa.ts';
import { enPwa } from '../src/i18n/en-pwa.ts';
import { createWakeLock, type WakeLockEnv, type WakeLockSentinelLike } from '../src/features/pwa/domain/wake-lock.ts';

function fakeEnv() {
  let visible: 'visible' | 'hidden' = 'visible';
  let listener: (() => void) | null = null;
  const sentinels: (WakeLockSentinelLike & { released: boolean; fire: () => void })[] = [];
  const env: WakeLockEnv = {
    wakeLock: {
      async request() {
        let onRelease: () => void = () => undefined;
        const s = {
          released: false,
          async release() {
            s.released = true;
          },
          addEventListener(_t: 'release', l: () => void) {
            onRelease = l;
          },
          fire() {
            onRelease();
          },
        };
        sentinels.push(s);
        return s;
      },
    },
    visibilityState: () => visible,
    onVisibilityChange: (l) => {
      listener = l;
      return () => {
        listener = null;
      };
    },
  };
  return {
    env,
    sentinels,
    setVisible(v: 'visible' | 'hidden') {
      visible = v;
      listener?.();
    },
    hasListener: () => listener !== null,
  };
}
const tick = () => new Promise((r) => setTimeout(r, 0));

test('the lock is taken on start and given back on stop', async () => {
  const f = fakeEnv();
  const c = createWakeLock(f.env);
  c.start();
  await tick();
  assert.equal(c.held(), true);
  await c.stop();
  assert.equal(c.held(), false);
  assert.equal(f.sentinels[0].released, true);
  assert.equal(f.hasListener(), false);
});

test('it is asked for again when the page comes back', async () => {
  const f = fakeEnv();
  const changes: boolean[] = [];
  const c = createWakeLock(f.env, (h) => changes.push(h));
  c.start();
  await tick();
  f.sentinels[0].fire(); // the browser drops it when the page hides
  assert.equal(c.held(), false);
  f.setVisible('hidden');
  await tick();
  assert.equal(f.sentinels.length, 1, 'no request while hidden');
  f.setVisible('visible');
  await tick();
  assert.equal(f.sentinels.length, 2);
  assert.equal(c.held(), true);
  assert.deepEqual(changes, [true, false, true]);
});

test('a second start does not take a second lock', async () => {
  const f = fakeEnv();
  const c = createWakeLock(f.env);
  c.start();
  c.start();
  await tick();
  assert.equal(f.sentinels.length, 1);
});

test('a stop before the lock arrives releases it at once', async () => {
  const f = fakeEnv();
  const c = createWakeLock(f.env);
  c.start();
  await c.stop();
  await tick();
  assert.equal(c.held(), false);
  assert.equal(f.sentinels[0].released, true);
});

test('a browser without wake lock, or one that refuses, leaves the screen alone', async () => {
  const none = createWakeLock({ visibilityState: () => 'visible', onVisibilityChange: () => () => undefined });
  none.start();
  await tick();
  assert.equal(none.held(), false);
  const refused = createWakeLock({
    wakeLock: { request: async () => { throw new Error('denied'); } },
    visibilityState: () => 'visible',
    onVisibilityChange: () => () => undefined,
  });
  refused.start();
  await tick();
  assert.equal(refused.held(), false);
});

test('the manifest is installable and its icons exist', () => {
  const m = JSON.parse(readFileSync('public/manifest.webmanifest', 'utf8'));
  assert.equal(m.display, 'standalone');
  assert.ok(m.start_url && m.scope && m.name && m.short_name);
  const sizes = m.icons.map((i: { sizes: string }) => i.sizes);
  assert.ok(sizes.includes('192x192') && sizes.includes('512x512'));
  assert.ok(m.icons.some((i: { purpose: string }) => i.purpose === 'maskable'));
  for (const icon of m.icons) assert.ok(existsSync('public' + icon.src), icon.src);
  assert.ok(existsSync('public/offline.html') && existsSync('public/sw.js'));
});

test('the install copy exists in both languages', () => {
  assert.deepEqual(Object.keys(arPwa).sort(), Object.keys(enPwa).sort());
});
