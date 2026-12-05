import assert from 'node:assert/strict';
import { test } from 'node:test';
import { arApprovals } from '../src/i18n/ar-approvals.ts';
import { formatPlural } from '../src/lib/format.ts';

const t = (key: string, vars?: Record<string, string | number>) =>
  (arApprovals[key] ?? key).replace(/\{(\w+)\}/g, (_whole, name: string) => String(vars?.[name] ?? ''));

test('the approvals badge agrees at every count, including eleven and up', () => {
  const keys = {
    one: 'approvals.pending.one',
    two: 'approvals.pending.two',
    few: 'approvals.pending.few',
    many: 'approvals.pending.many',
  };
  const at = (count: number) => formatPlural(count, 'ar', t, keys);
  assert.equal(at(1), 'واحد مستني');
  assert.equal(at(2), 'اتنين مستنيين');
  assert.equal(at(3), '3 مستنيين');
  assert.equal(at(11), '11 مستني');
});

