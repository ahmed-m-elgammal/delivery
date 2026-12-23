import assert from 'node:assert/strict';
import { test } from 'node:test';
import {
  ADMIN_NAV,
  ADMIN_NAV_GROUPS,
  VENDOR_NAV,
  navSections,
  splitNav,
} from '../src/components/ui/nav-model.ts';

test('the admin menu keeps all twenty-one destinations in their order', () => {
  assert.equal(ADMIN_NAV.length, 21);
  assert.deepEqual(
    ADMIN_NAV.map((item) => item.key),
    [
      'overview',
      'board',
      'vendors',
      'orders',
      'customers',
      'riders',
      'refusals',
      'settlements',
      'approvals',
      'offers',
      'promos',
      'wallet',
      'wallets',
      'analytics',
      'ops',
      'dispatch',
      'stuck',
      'growth',
      'admins',
      'audit',
      'settings',
    ],
  );
});

test('every destination sits under one of the five groups, in the declared order', () => {
  const sections = navSections(ADMIN_NAV);
  assert.deepEqual(
    sections.map((section) => section.group),
    [...ADMIN_NAV_GROUPS],
  );
  assert.ok(sections.every((section) => section.items.length > 0));
  assert.equal(sections.flatMap((section) => section.items).length, 21);
});

test('each heading takes its copy from the admin file', () => {
  for (const section of navSections(ADMIN_NAV)) {
    assert.equal(section.labelKey, `admin.navGroup.${section.group}`);
  }
});

test('the vendor menu stays one section with no heading', () => {
  const sections = navSections(VENDOR_NAV);
  assert.equal(sections.length, 1);
  assert.equal(sections[0].labelKey, '');
  assert.equal(sections[0].items.length, VENDOR_NAV.length);
});

test('splitting the drawer rows loses none of them', () => {
  const { primary, rest } = splitNav(ADMIN_NAV, ['overview', 'board', 'orders', 'settlements']);
  assert.equal(primary.length, 4);
  assert.equal(primary.length + rest.length, ADMIN_NAV.length);
  // The rows the tabs already carry drop out with their tabs, so the drawer
  // shows only the groups that still have rows in it.
  assert.deepEqual(
    navSections(rest).map((section) => section.group),
    ['orders', 'money', 'ops', 'admin'],
  );
});
