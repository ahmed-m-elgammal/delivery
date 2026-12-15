import assert from 'node:assert/strict';
import { test } from 'node:test';
import { csvCell, piastersToEgp, toCsv } from '../src/lib/csv.ts';
import { overviewCsv } from '../src/features/admin-overview/domain/overview-csv.ts';

test('cells with commas, quotes or newlines are quoted', () => {
  assert.equal(csvCell('a,b'), '"a,b"');
  assert.equal(csvCell('say "hi"'), '"say ""hi"""');
  assert.equal(csvCell('plain'), 'plain');
  assert.equal(csvCell(12), '12');
});

test('a text cell that looks like a formula is defused, a negative number is kept', () => {
  assert.equal(csvCell('=SUM(A1)'), "'=SUM(A1)");
  assert.equal(csvCell('@x'), "'@x");
  assert.equal(csvCell(-5), '-5');
});

test('piasters become EGP without float maths', () => {
  assert.equal(piastersToEgp(12550), '125.50');
  assert.equal(piastersToEgp(5), '0.05');
  assert.equal(piastersToEgp(0), '0.00');
  assert.equal(piastersToEgp(-250), '-2.50');
});

test('rows are CRLF separated with a header', () => {
  assert.equal(toCsv(['a', 'b'], [[1, 'x']]), 'a,b\r\n1,x\r\n');
});

test('the overview CSV lists every recent day with amounts in EGP', () => {
  const day = {
    day: '2026-12-04',
    placed: 3,
    open: 1,
    delivered: 2,
    lost: 0,
    salesPiasters: 12550,
    feesPiasters: 3750,
    incomePiasters: 750,
    vendorDiscountPiasters: 0,
    promoCostPiasters: 0,
  };
  const csv = overviewCsv({ today: day, recentDays: [day], commissionPct: 20 }, ['day', 'placed']);
  assert.equal(csv, 'day,placed\r\n2026-12-04,3,1,2,0,125.50,37.50,7.50\r\n');
});
