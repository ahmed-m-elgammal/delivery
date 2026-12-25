// The Sent tab: everything an admin wrote, with the moment each push was due.
// That moment is a timestamp, and the screen handed it straight to formatDay,
// which takes a calendar day: Number('25T18:29:07+00:00') is NaN, so Intl got
// an invalid Date and threw RangeError "Invalid time value". The first admin to
// open the tab lost the whole page to "Application error". Every row broke, and
// an old row with no scheduled_for would break it again, so this test draws a
// real timestamp, a null one and a broken one, in both languages.
import assert from 'node:assert/strict';
import { test } from 'node:test';
import { createElement } from 'react';
import './harness/register.mjs';

const { renderScreen } = await import('./harness/render.ts');
const { SentList } = await import(
  '@/features/admin-notifications/presentation/components/SentList'
);

const REAL = '2026-12-25T18:29:07.323147+00:00';

function row(overrides: Record<string, unknown> = {}) {
  return {
    id: 'b7b6bb14-0a4e-41ed-b383-6af4c7d27457',
    titleAr: 'اختبار صورة',
    titleEn: 'Photo test',
    bodyAr: 'هذه واحدة معها صورة.',
    bodyEn: 'This one carries a picture.',
    imageUrl: null,
    targetCount: 1,
    scheduledFor: REAL,
    createdAt: REAL,
    canceledAt: null,
    createdBy: 'Ahmed ElGammal',
    state: 'sent',
    sentCount: 1,
    droppedCount: 0,
    failedCount: 0,
    note: null,
    ...overrides,
  };
}

function screen(rows: unknown[], locale: 'en' | 'ar') {
  return renderScreen(
    createElement(SentList, { state: { loading: false, sent: rows } as never }),
    locale,
  );
}

test('a real timestamp reads as a day and a clock, in both languages', () => {
  for (const locale of ['en', 'ar'] as const) {
    const text = screen([row()], locale);
    // a day and a year, not NaN and not the raw ISO string: English carries the
    // month name (25 Dec 2026), Arabic the day-first form (25-12-2026)
    const day = locale === 'en' ? /\d{1,2} [A-Z][a-z]{2} \d{4}/ : /\d{1,2}-\d{1,2}-\d{4}/;
    assert.match(text, day, `${locale}: no day in "${text}"`);
    assert.doesNotMatch(text, /NaN|Invalid|2026-12-25T/, `${locale}: raw or broken date in "${text}"`);
    assert.match(text, locale === 'en' ? /Photo test/ : /اختبار صورة/);
  }
});

test('a row with no scheduled_for renders without throwing', () => {
  for (const locale of ['en', 'ar'] as const) {
    const text = screen([row({ scheduledFor: null })], locale);
    assert.match(text, locale === 'en' ? /not scheduled/ : /من غير ميعاد/, text);
    assert.doesNotMatch(text, /NaN|Invalid|undefined|null/, `${locale}: "${text}"`);
  }
});

test('a row whose scheduled_for is broken renders without throwing', () => {
  for (const bad of ['null', 'not-a-date', '', '2026-13-45T99:99:99Z']) {
    const text = screen([row({ scheduledFor: bad })], 'en');
    assert.match(text, /not scheduled/, `"${bad}" rendered "${text}"`);
  }
});

test('a good row and a broken one share a list without taking the page down', () => {
  const text = screen([row(), row({ id: 'x', scheduledFor: null, state: 'skipped' })], 'en');
  assert.match(text, /Photo test/);
  assert.match(text, /not scheduled/);
  assert.match(text, /skipped/i);
});
