import assert from 'node:assert/strict';
import { test } from 'node:test';
import { actorNameOr, parseAuditRow, recordCell } from '../src/features/admin-audit/domain/audit.ts';

// The audit page read a live log and printed "#NaN" in the On column of every
// row, settings and order rows alike. audit_feed (0146) prefixes ids because two
// tables' bigserials share a page, and the row passed that id through Number().
// These cases hold the id as the feed gives it.

test('a record id keeps the prefix the feed gave it', () => {
  assert.equal(recordCell('audit:1234'), '#audit:1234');
  assert.equal(recordCell('settings:56'), '#settings:56');
});

test('no record id turns into NaN, whichever table it came from', () => {
  for (const id of ['audit:1', 'settings:1', 'audit:999999']) {
    const cell = recordCell(parseAuditRow({
      id,
      actor_id: null,
      action: 'settings_changed',
      table_name: 'settings',
      row_id: 'commission_pct',
      diff: { old: 25, new: 27 },
      at: '2026-12-16T10:14:00.000Z',
    }).id);
    assert.equal(cell, `#${id}`);
    assert.ok(!cell.includes('NaN'), `"${cell}" must not say NaN`);
  }
});

test('two rows from different tables never collapse to the same id', () => {
  const order = recordCell('audit:7');
  const setting = recordCell('settings:7');
  assert.notEqual(order, setting);
});

test('a row that recorded no actor says so', () => {
  assert.equal(actorNameOr(null, null, 'Unknown admin'), 'Unknown admin');
});

test('a row whose actor did not resolve shows the id it recorded', () => {
  // the name lookup missed this one, but the row still names somebody: showing
  // "Unknown admin" would hide a recorded uuid and read the same for two admins
  const shown = actorNameOr(null, '3f9a1c2b-0000-4000-8000-000000000000', 'Unknown admin');
  assert.equal(shown, '3f9a1c2b');
  assert.notEqual(shown, 'Unknown admin');
});

test('a resolved name wins over the id', () => {
  assert.equal(actorNameOr('Mona', '3f9a1c2b-0000-4000-8000-000000000000', 'Unknown admin'), 'Mona');
});
