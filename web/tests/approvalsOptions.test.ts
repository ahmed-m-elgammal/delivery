// An options proposal in the admin queue: read, found by a search, and shown
// with its add-on prices before anyone approves it. The queue used to parse
// only name, variants and availability, so this is the part that used to be
// approved blind.
import assert from 'node:assert/strict';
import { test } from 'node:test';
import { createElement } from 'react';
import type { PendingEditRow } from '../src/features/menu-approvals/domain/approvals.ts';
import { matchesApprovalQuery, parseEdit } from '../src/features/menu-approvals/domain/approvals.ts';
import './harness/register.mjs';

const { renderScreen } = await import('./harness/render.ts');
const { OptionProposal } = await import(
  '../src/features/menu-approvals/presentation/components/OptionProposal.tsx'
);

const row = (proposed: Record<string, unknown>): PendingEditRow => ({
  id: 'e1',
  proposed,
  submitted_at: '2026-12-12T09:00:00+02:00',
  item_id: 'i1',
  items: { name: { ar: 'كباب', en: 'Kebab' }, item_variants: [{ id: 'v1', label: {}, price: 14000 }] },
  vendors: { name: { ar: 'أبو طارق', en: 'Abu Tarek' } },
});

const groups = [
  {
    name: { ar: 'إضافات', en: 'Add-ons' },
    kind: 'extra',
    min_select: 0,
    max_select: 2,
    options: [
      { name: { ar: 'جبنة زيادة', en: 'Extra cheese' }, price: 500, is_available: true },
      { name: { ar: 'طحينة زيادة', en: 'Extra tahini' }, price: 300, is_available: false },
    ],
  },
];

test('an options proposal carries its groups, prices and switched-off options', () => {
  const edit = parseEdit(row({ option_groups: groups }));
  assert.deepEqual(edit.optionGroups, [
    {
      name: { ar: 'إضافات', en: 'Add-ons' },
      kind: 'extra',
      minSelect: 0,
      maxSelect: 2,
      options: [
        { name: { ar: 'جبنة زيادة', en: 'Extra cheese' }, pricePiasters: 500, available: true },
        { name: { ar: 'طحينة زيادة', en: 'Extra tahini' }, pricePiasters: 300, available: false },
      ],
    },
  ]);
});

test('an edit that does not touch the choices says so, and an empty set means none are left', () => {
  assert.equal(parseEdit(row({ needs_preparation: false })).optionGroups, null);
  assert.deepEqual(parseEdit(row({ option_groups: [] })).optionGroups, []);
  assert.equal(parseEdit(row({ option_groups: [] })).optionsProblem, null);
});

test('a proposal whose choices cannot be read is marked, never shown as "no choices"', () => {
  const unreadable = parseEdit(row({ option_groups: 'soon' }));
  assert.equal(unreadable.optionGroups, null);
  assert.equal(unreadable.optionsProblem, 'unreadable');

  const incomplete = parseEdit(row({ option_groups: [{ name: { en: 'Sauce' }, kind: 'choice', options: [] }] }));
  assert.equal(incomplete.optionsProblem, 'incomplete');
  assert.equal(parseEdit(row({ option_groups: groups })).optionsProblem, null);
});

test('a one-answer group shows a maximum of one, not "no limit"', () => {
  const one = parseEdit(
    row({
      option_groups: [
        { name: { en: 'Bread' }, kind: 'choice', min_select: 1, max_select: null, options: groups[0]?.options },
      ],
    }),
  );
  const english = renderScreen(createElement(OptionProposal, { groups: one.optionGroups }), 'en');
  assert.match(english, /Most the customer picks: 1/);
  assert.doesNotMatch(english, /No limit/);
});

test('a group that asks for more than is switched on is marked for the admin', () => {
  const short = parseEdit(
    row({
      option_groups: [
        {
          name: { en: 'Bread' },
          kind: 'choice',
          min_select: 1,
          max_select: 1,
          options: [{ name: { en: 'Baladi' }, price: 0, is_available: false }],
        },
      ],
    }),
  );
  const english = renderScreen(createElement(OptionProposal, { groups: short.optionGroups }), 'en');
  assert.match(english, /more choices than are switched on/);
});

test('a search finds an option by its name and by its add-on', () => {
  const edit = parseEdit(row({ option_groups: groups }));
  assert.equal(matchesApprovalQuery(edit, 'cheese'), true);
  assert.equal(matchesApprovalQuery(edit, 'جبنة'), true);
  assert.equal(matchesApprovalQuery(edit, '5'), true);
  assert.equal(matchesApprovalQuery(edit, 'onion'), false);
});

test('the queue shows the proposed choices and their prices, in both languages', () => {
  const edit = parseEdit(row({ option_groups: groups }));
  const english = renderScreen(createElement(OptionProposal, { groups: edit.optionGroups }), 'en');
  assert.match(english, /Proposed choices/);
  assert.match(english, /Approving publishes these choices/);
  assert.match(english, /Add-ons/);
  assert.match(english, /Extra cheese/);
  assert.match(english, /5 EGP/);
  assert.match(english, /3 EGP/);
  assert.match(english, /Off/);

  const arabic = renderScreen(createElement(OptionProposal, { groups: edit.optionGroups }), 'ar');
  assert.match(arabic, /الاختيارات المقترحة/);
  assert.match(arabic, /إضافات/);
  assert.match(arabic, /جبنة زيادة/);
  assert.match(arabic, /5 جنيه/);
  assert.match(arabic, /موقوف/);
});

test('a proposal that clears every choice says that instead of showing an empty list', () => {
  const english = renderScreen(createElement(OptionProposal, { groups: [] }), 'en');
  assert.match(english, /removes every choice from the item/);
  const arabic = renderScreen(createElement(OptionProposal, { groups: [] }), 'ar');
  assert.match(arabic, /يحذف كل اختيارات الصنف/);
});

test('an edit with no choices section renders nothing at all', () => {
  assert.equal(renderScreen(createElement(OptionProposal, { groups: null }), 'en'), '');
});
