import assert from 'node:assert/strict';
import { test } from 'node:test';
import {
  dayToField,
  fieldToDay,
  isDayInputComplete,
  maskDayInput,
} from '../src/lib/date-field.ts';

test('typing groups the digits as day, month, year', () => {
  assert.equal(maskDayInput('3'), '3');
  assert.equal(maskDayInput('311'), '31-1');
  assert.equal(maskDayInput('31122026'), '31-12-2026');
  assert.equal(maskDayInput('31/12/2026'), '31-12-2026');
  assert.equal(maskDayInput('31-12-2026-99'), '31-12-2026');
});

test('Arabic-Indic digits read as the same day', () => {
  assert.equal(maskDayInput('٣١-١٢-٢٠٢٦'), '31-12-2026');
  assert.equal(fieldToDay('٣١-١٢-٢٠٢٦'), '2026-12-31');
});

test('a stored day shows day first and comes back the same', () => {
  assert.equal(dayToField('2026-12-05'), '05-12-2026');
  assert.equal(fieldToDay('05-12-2026'), '2026-12-05');
  assert.equal(dayToField(''), '');
});

test('a day that does not exist is refused, not silently moved', () => {
  assert.equal(fieldToDay('31-02-2026'), null);
  assert.equal(fieldToDay('05-13-2026'), null);
  assert.equal(fieldToDay('00-01-2026'), null);
});

test('a half-typed day is still typing, not wrong', () => {
  assert.equal(isDayInputComplete('31-12'), false);
  assert.equal(isDayInputComplete('31-12-202'), false);
  assert.equal(isDayInputComplete('31-12-2026'), true);
  assert.equal(fieldToDay('31-12'), null);
});
