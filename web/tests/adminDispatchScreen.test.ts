// The Dispatch screen itself, rendered with the real dictionaries. What is
// enforced here, on the screen and not only in a helper:
//   - the waiting tile reads the number of parts waiting, in English and Arabic;
//   - the top lead and the live lead read that same number, in English and Arabic;
//   - the by-hour column still reads each hour's own measured number;
//   - a card where no wait is measured still says so instead of rendering nothing.
// The helper tests pin the arithmetic; this file fails if the screen goes back to
// reading the chart sum.
//
// N below is the row count of the DEMO list. That is a property of the demo
// payload, not a rule: the live list is capped at 200 rows and the number counts
// every waiting part, so above 200 the number is right and the list is capped.
import assert from 'node:assert/strict';
import { test } from 'node:test';
import { createElement } from 'react';
import type { DispatchGaps } from '../src/features/admin-ops/domain/dispatch.ts';
import type { AdminDispatchState } from '../src/features/admin-ops/presentation/useAdminDispatch.ts';
import './harness/register.mjs';

const { renderScreen } = await import('./harness/render.ts');
const { DispatchView } = await import('../src/features/admin-ops/presentation/components/DispatchView.tsx');
const { adminOpsRepository } = await import('../src/features/admin-ops/data/mock-ops-repository.ts');

function render(gaps: DispatchGaps, locale: 'en' | 'ar'): string {
  const state: AdminDispatchState = {
    status: 'ready',
    gaps,
    period: '7d',
    failure: null,
    stale: false,
    setPeriod: () => {},
    reload: () => {},
  };
  return renderScreen(createElement(DispatchView, { state }), locale);
}

const demo = () => adminOpsRepository.dispatchGaps('7d');
const measured = (gaps: DispatchGaps) => gaps.byHour.reduce((sum, row) => sum + row.unassigned, 0);

test('the demo has a waiting part with no measured wait, so the screen can be wrong', async () => {
  const gaps = await demo();
  assert.ok(gaps.unassigned.length > measured(gaps), 'the chart sums fewer parts than the list holds');
  // the Arabic plural wording below is the 3 to 10 form
  assert.ok(gaps.unassigned.length >= 3 && gaps.unassigned.length <= 10, 'demo count is in the few range');
});

test('the waiting tile and both leads say every waiting part, in English', async () => {
  const gaps = await demo();
  const n = gaps.unassigned.length;
  const text = render(gaps, 'en');
  assert.ok(text.includes(`Parts waiting for a rider ${n}`), `tile reads ${n}`);
  assert.ok(text.includes(`and ${n} are still waiting for a rider`), `top lead reads ${n}`);
  assert.ok(text.includes(`${n} parts are waiting for a rider right now`), `live lead reads ${n}`);
});

test('the waiting tile and both leads say every waiting part, in Arabic', async () => {
  const gaps = await demo();
  const n = gaps.unassigned.length;
  const text = render(gaps, 'ar');
  assert.ok(text.includes(`أجزاء مستنية طيار ${n}`), `tile reads ${n}`);
  assert.ok(text.includes(`و${n} لسه من غير طيار`), `top lead reads ${n}`);
  assert.ok(text.includes(`${n} أجزاء مستنية طيار دلوقتي`), `live lead reads ${n}`);
});

test('the by-hour column keeps each hour its own measured number', async () => {
  const gaps = await demo();
  const total = gaps.unassigned.length;
  assert.ok(
    gaps.byHour.some((row) => row.unassigned !== total),
    'some hour differs from the total, or this test cannot tell the two apart',
  );
  for (const locale of ['en', 'ar'] as const) {
    const text = render(gaps, locale);
    for (const row of gaps.byHour) {
      assert.ok(
        text.includes(`${row.hour}:00 ${row.parts} ${row.unassigned} `),
        `${locale}: hour ${row.hour} reads parts ${row.parts}, waiting ${row.unassigned}`,
      );
    }
  }
});

test('when no waiting part has a measured wait, the card says so and the tile still counts it', async () => {
  const gaps = await demo();
  const unmeasured = gaps.unassigned.filter((row) => row.ageMin === null).slice(0, 1);
  assert.equal(unmeasured.length, 1, 'the demo has a part with no measured wait');
  // the tile reads the server's count of waiting parts (0135), so the payload
  // that holds one part says one, whatever the measured slice adds up to
  const only: DispatchGaps = { ...gaps, byHour: [], unassigned: unmeasured, unassignedTotal: 1 };
  const en = render(only, 'en');
  assert.ok(en.includes('1 of the waiting parts has no measured wait yet'), 'English says the wait is unmeasured');
  assert.ok(en.includes('Parts waiting for a rider 1'), 'English tile counts it');
  const ar = render(only, 'ar');
  assert.ok(ar.includes('وفيه جزء واحد من المستنيين استناه مش مقيس'), 'Arabic says the wait is unmeasured');
  assert.ok(ar.includes('أجزاء مستنية طيار 1'), 'Arabic tile counts it');
});

test('beside measured waits, the card says how many waiting parts have none', async () => {
  const gaps = await demo();
  const none = gaps.unassigned.filter((row) => row.ageMin === null).length;
  assert.equal(none, 1, 'the demo has one unmeasured part next to measured ones');
  assert.ok(gaps.unassigned.length > none, 'measured waits are on screen too, so this is the bar-list branch');
  assert.ok(render(gaps, 'en').includes('1 of the waiting parts has no measured wait yet'), 'English note');
  assert.ok(render(gaps, 'ar').includes('وفيه جزء واحد من المستنيين استناه مش مقيس'), 'Arabic note');
});
