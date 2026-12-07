// The waiting list is cut at 200 in two places: 0095's `limit 200` in SQL, and
// WAITING_LIST_CAP in the dispatch screen. The screen needs its own copy only
// for a payload from before 0135, which carries no total: a full 200-row list
// from that payload may be cut, a shorter one is not evidence of a cut. If the
// two numbers drift the screen goes quiet on a cut list and it reads as
// complete, so this file holds them together and pins the boundary.
import assert from 'node:assert/strict';
import { test } from 'node:test';
import { readFileSync } from 'node:fs';
import { createElement } from 'react';
import './harness/register.mjs';
const { markup } = await import('./harness/anchors.ts');
const { DispatchView } = await import('../src/features/admin-ops/presentation/components/DispatchView.tsx');
const { dispatchState, waiting } = await import('./harness/drill.ts');

const repo = new URL('../../', import.meta.url);
const sql = readFileSync(new URL('supabase/migrations/0095_dispatch_age_unknown.sql', repo), 'utf8');
const view = readFileSync(
  new URL('web/src/features/admin-ops/presentation/components/DispatchView.tsx', repo),
  'utf8',
);
const capInSql = /limit (\d+)/.exec(sql)?.[1] ?? null;
const capInView = /const WAITING_LIST_CAP = (\d+)/.exec(view)?.[1] ?? null;

test('the screen and the SQL agree on where the waiting list is cut', () => {
  assert.ok(capInSql, 'no `limit N` in 0095: this test can no longer see the cap it guards');
  assert.ok(capInView, 'no WAITING_LIST_CAP in DispatchView.tsx: the cap moved or was renamed');
  assert.equal(
    capInView,
    capInSql,
    `0095 cuts the waiting list at ${capInSql} and the screen assumes ${capInView}: ` +
      'change WAITING_LIST_CAP in DispatchView.tsx to match, and the renders below follow it',
  );
});

test('a payload with no total says the list may be incomplete at the cap, and stays quiet below it', () => {
  const cap = Number(capInView);
  const atCap = markup(createElement(DispatchView as never, { state: dispatchState(waiting(cap, null)) }));
  assert.match(atCap, /list may be incomplete/i, 'a full list with no total read as complete');

  const under = markup(createElement(DispatchView as never, { state: dispatchState(waiting(cap - 1, null)) }));
  assert.doesNotMatch(under, /list may be incomplete/i, 'a short list with no total claimed it may be cut');
});

test('a payload that carries a total says how many of how many, whatever the cap', () => {
  const cap = Number(capInView);
  const html = markup(createElement(DispatchView as never, { state: dispatchState(waiting(cap, cap + 140)) }));
  assert.match(html, new RegExp(`${cap} of ${cap + 140}`), 'a cut list with a total did not say how much it shows');
});
