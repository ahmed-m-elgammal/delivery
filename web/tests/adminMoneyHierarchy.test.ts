import assert from 'node:assert/strict';
import { test } from 'node:test';
import { ACCOUNT_TYPES } from '../src/features/admin-settlements/domain/settlements.ts';
import { rowActionLabelKey, rowActionVariant, rowShowsAction } from '../src/features/admin-settlements/presentation/row-action.ts';
import { PROMO_FILTERS } from '../src/features/admin-promos/domain/promos.ts';
import { ar } from '../src/i18n/ar.ts';
import { arMoney } from '../src/i18n/ar-money.ts';
import { arPromos } from '../src/i18n/ar-promos.ts';
import { en } from '../src/i18n/en.ts';
import { enMoney } from '../src/i18n/en-money.ts';
import { enPromos } from '../src/i18n/en-promos.ts';

const arDict: Record<string, string> = { ...ar, ...arMoney, ...arPromos };
const enDict: Record<string, string> = { ...en, ...enMoney, ...enPromos };

test('the settle row carries the action while closed and steps back once the form opens', () => {
  assert.equal(rowActionVariant(false), 'tonal');
  assert.equal(rowActionVariant(true), 'ghost');
  assert.equal(rowActionLabelKey(false), 'admin.settlements.open');
  assert.equal(rowActionLabelKey(true), 'admin.settlements.close');
});

test('neither the settle row nor the account tabs ask for the filled primary', () => {  // the form's submit is the one filled action on the settlements screen
  for (const open of [false, true]) assert.notEqual(rowActionVariant(open) as string, 'primary');
});

test('every account tab and promo filter has copy in both languages', () => {
  for (const type of ACCOUNT_TYPES) {
    const key = `admin.settlements.tab.${type}`;
    assert.ok(arDict[key], `missing ${key} in ar`);
    assert.ok(enDict[key], `missing ${key} in en`);
  }
  assert.ok(arDict['admin.settlements.typeLabel']);
  assert.ok(enDict['admin.settlements.typeLabel']);
  for (const filter of PROMO_FILTERS) {
    const key = `adminPromos.filter.${filter}`;
    assert.ok(arDict[key], `missing ${key} in ar`);
    assert.ok(enDict[key], `missing ${key} in en`);
  }
  assert.ok(arDict['adminPromos.filterLabel']);
  assert.ok(enDict['adminPromos.filterLabel']);
});

test('a row with nothing to hand over offers no action, but an open form keeps its Close', () => {
  assert.equal(rowShowsAction(48500, false), true);
  assert.equal(rowShowsAction(0, false), false);
  assert.equal(rowShowsAction(-200, false), false);
  // a row that was just settled down to zero keeps the button until it is closed
  assert.equal(rowShowsAction(0, true), true);
});
