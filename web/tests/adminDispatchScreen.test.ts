// The Dispatch screen itself, rendered with the real dictionaries: the number a
// reader sees on the waiting tile and in the lead is the number of parts waiting,
// including the part whose wait nobody measured. The helper tests pin the
// arithmetic; this one fails if the screen goes back to reading the chart sum.
//
// N below is the row count of the DEMO list. That is a property of the demo
// payload, not a rule: the live list is capped at 200 rows and the number counts
// every waiting part, so above 200 the number is right and the list is capped.
import assert from 'node:assert/strict';
import { test } from 'node:test';
import { createElement } from 'react';
import './harness/register.mjs';

const { renderScreen } = await import('./harness/render.ts');
const { DispatchView } = await import('../src/features/admin-ops/presentation/components/DispatchView.tsx');
const { adminOpsRepository } = await import('../src/features/admin-ops/data/mock-ops-repository.ts');

async function screen(locale: 'en' | 'ar'): Promise<{ text: string; rows: number; measured: number }> {
  const gaps = await adminOpsRepository.dispatchGaps('7d');
  const state = {
    status: 'ready',
    gaps,
    period: '7d',
    failure: null,
    stale: false,
    setPeriod: () => {},
    reload: () => {},
  };
  const text = renderScreen(createElement(DispatchView, { state: state as never }), locale);
  return {
    text,
    rows: gaps.unassigned.length,
    measured: gaps.byHour.reduce((sum, row) => sum + row.unassigned, 0),
  };
}

test('the demo has a waiting part with no measured wait, so the screen can be wrong', async () => {
  const { rows, measured } = await screen('en');
  assert.ok(rows > measured, 'the chart sums fewer parts than the list holds');
});

test('the waiting tile and the lead say every waiting part, in English', async () => {
  const { text, rows } = await screen('en');
  assert.ok(text.includes(`Parts waiting for a rider ${rows}`), `tile reads ${rows}`);
  assert.ok(text.includes(`and ${rows} are still waiting for a rider`), `lead reads ${rows}`);
  assert.ok(text.includes(`${rows} parts are waiting for a rider right now`), `live lead reads ${rows}`);
});

test('the waiting tile says every waiting part, in Arabic', async () => {
  const { text, rows } = await screen('ar');
  assert.ok(text.includes(`أجزاء مستنية طيار ${rows}`), `tile reads ${rows}`);
});
