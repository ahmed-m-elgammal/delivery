// A branch's point, as the admin screen reads and writes it (0235).
//
// The screen's job is narrow and easy to get wrong in two ways: showing a point
// the database does not hold, and letting a pair that is not a point reach the
// function. Both are tested here, without a browser or a database.
import assert from 'node:assert/strict';
import { test } from 'node:test';
import {
  BranchLocationError,
  branchLocationFailureFor,
  parseBranchRow,
  roundPoint,
  validateBranchPoint,
} from '../src/features/admin-vendors/domain/branch-location.ts';

const row = (lat: number | null, lon: number | null) => ({
  id: 'b1',
  name: 'Arish',
  address: 'El Arish, North Sinai',
  lat,
  lon,
  is_active: true,
});

test('a branch row keeps its point only when both halves make one', () => {
  assert.deepEqual(parseBranchRow(row(31.1316, 33.7984)).point, { lat: 31.1316, lon: 33.7984 });
  // a branch nobody has pinned is a real state, not a pin at zero
  assert.equal(parseBranchRow(row(null, null)).point, null);
  assert.equal(parseBranchRow(row(31.1316, null)).point, null);
  assert.equal(parseBranchRow(row(null, 33.7984)).point, null);
  // the null island is what a device reports before it has a fix
  assert.equal(parseBranchRow(row(0, 0)).point, null);
});

test('the rest of the row survives the read, whatever the point', () => {
  const branch = parseBranchRow({ ...row(null, null), name: null, address: null });
  assert.equal(branch.name, '');
  assert.equal(branch.address, '');
  assert.equal(branch.isActive, true);
});

test('a point is checked against the same line the function draws', () => {
  assert.equal(validateBranchPoint({ lat: 31.1316, lon: 33.7984 }), null);
  assert.equal(validateBranchPoint({ lat: -90, lon: 180 }), null);
  // clearing the point is a save, not a missing value
  assert.equal(validateBranchPoint(null), null);
  assert.equal(validateBranchPoint({ lat: 91, lon: 33.7984 }), 'invalidPoint');
  assert.equal(validateBranchPoint({ lat: 31.1316, lon: 181 }), 'invalidPoint');
  assert.equal(validateBranchPoint({ lat: Number.NaN, lon: 33.7984 }), 'invalidPoint');
  assert.equal(validateBranchPoint({ lat: 0, lon: 0 }), 'invalidPoint');
});

test('a saved point is rounded to what the pin shows', () => {
  assert.deepEqual(roundPoint({ lat: 31.131612345, lon: 33.798498765 }), { lat: 31.13161, lon: 33.7985 });
  assert.deepEqual(roundPoint({ lat: 31.1316, lon: 33.7984 }), { lat: 31.1316, lon: 33.7984 });
});

test("the function's refusals become the sentences the screen shows", () => {
  assert.equal(branchLocationFailureFor({ code: '42501' }), 'notAllowed');
  assert.equal(branchLocationFailureFor({ message: 'branch_location:invalid_point' }), 'invalidPoint');
  assert.equal(branchLocationFailureFor({ message: 'branch_location:branch_not_found' }), 'notFound');
  // anything unread is a plain failure, never a quiet success
  assert.equal(branchLocationFailureFor({ message: 'connection lost' }), 'failed');
  assert.equal(branchLocationFailureFor({}), 'failed');
});

test('the error carries the code the screen words', () => {
  const error = new BranchLocationError('invalidPoint');
  assert.equal(error.code, 'invalidPoint');
  assert.ok(error instanceof Error);
});
