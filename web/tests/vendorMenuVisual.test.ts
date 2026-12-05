import assert from 'node:assert/strict';
import { test } from 'node:test';
import { itemPlainKey, menuLead } from '../src/features/menu/presentation/plain-menu.ts';

const f = {
  count: (value: number) => String(value),
  countNoun: (value: number, noun: string) => `${value} ${noun}`,
};

test('the lead counts the page and what is sold out on it', () => {
  const lead = menuLead({ shown: 10, soldOut: 3 }, f);
  assert.equal(lead.key, 'vendor.plain.menu.lead');
  assert.deepEqual(lead.vars, { shown: '10 item', soldOut: '3 item' });
});

test('a page with nothing sold out says every item can be ordered', () => {
  const lead = menuLead({ shown: 8, soldOut: 0 }, f);
  assert.equal(lead.key, 'vendor.plain.menu.leadAllOn');
  assert.equal(lead.vars.shown, '8 item');
});

test('an empty page says nothing matches', () => {
  assert.equal(menuLead({ shown: 0, soldOut: 0 }, f).key, 'vendor.plain.menu.leadEmpty');
});

test('each item says whether a customer can order it', () => {
  assert.equal(itemPlainKey(true), 'vendor.plain.menu.line.on');
  assert.equal(itemPlainKey(false), 'vendor.plain.menu.line.off');
});
