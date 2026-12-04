import assert from 'node:assert/strict';
import { test } from 'node:test';
import {
  MAX_PHONES,
  branchFailureFor,
  clampPrepTime,
  isValidPhone,
  normalizePhone,
  validateBranch,
  type BranchInput,
} from '../src/features/branch/domain/branch.ts';
import { ar } from '../src/i18n/ar.ts';
import { en } from '../src/i18n/en.ts';

const input: BranchInput = {
  nameAr: 'فرع السلام',
  nameEn: 'El Salam',
  addressAr: '',
  addressEn: '',
  phones: ['+201000000000'],
  prepTimeMin: 25,
};

test('a phone is stored with Western digits and no spaces or dashes', () => {
  assert.equal(normalizePhone('+20 100-000 0000'), '+201000000000');
  assert.equal(normalizePhone('٠١٠٠٠٠٠٠٠٠١'), '01000000001');
  assert.equal(normalizePhone('۰۱۰۰۰۰۰۰۰۱'), '0100000001');
});

test('a phone is 7 to 15 digits with an optional leading plus', () => {
  assert.equal(isValidPhone('01000000001'), true);
  assert.equal(isValidPhone('+201000000000'), true);
  assert.equal(isValidPhone('123456'), false);
  assert.equal(isValidPhone('1234567890123456'), false);
  assert.equal(isValidPhone('0100abc0001'), false);
});

test('the form is checked with the rules the server applies', () => {
  assert.equal(validateBranch(input), null);
  assert.equal(validateBranch({ ...input, nameAr: ' ', nameEn: '' }), 'invalidName');
  assert.equal(validateBranch({ ...input, nameAr: '' }), null);
  assert.equal(validateBranch({ ...input, phones: ['abc'] }), 'invalidPhones');
  const many = Array.from({ length: MAX_PHONES + 1 }, (_, i) => `0100000000${i}`);
  assert.equal(validateBranch({ ...input, phones: many }), 'invalidPhones');
});

test('server error codes map to screen failures', () => {
  assert.equal(branchFailureFor('update_branch:not_your_branch'), 'notAllowed');
  assert.equal(branchFailureFor('update_branch:invalid_prep_time'), 'invalidPrepTime');
  assert.equal(branchFailureFor('update_branch:invalid_phones'), 'invalidPhones');
  assert.equal(branchFailureFor('connection reset'), 'failed');
  assert.equal(branchFailureFor(undefined), 'failed');
});

test('every failure has a line in both languages', () => {
  for (const code of [
    'notSignedIn', 'notAllowed', 'branchNotFound', 'invalidName', 'invalidAddress',
    'invalidPhones', 'invalidPrepTime', 'failed',
  ]) {
    assert.ok(en[`branch.error.${code}`], `en ${code}`);
    assert.ok(ar[`branch.error.${code}`], `ar ${code}`);
  }
});

test('prep time stays inside the stepper range', () => {
  assert.equal(clampPrepTime(0), 5);
  assert.equal(clampPrepTime(500), 120);
  assert.equal(clampPrepTime(30), 30);
});
