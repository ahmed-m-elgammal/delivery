import assert from 'node:assert/strict';
import { test } from 'node:test';
import {
  DEFAULT_LOCALE,
  LOCALE_STORAGE_KEY,
  localeInSearch,
  resolveLocale,
} from '../src/i18n/locale-choice.ts';

test('the link decides the language, then the stored choice, then Arabic', () => {
  assert.equal(resolveLocale('?lang=en', null), 'en', 'the link wins with nothing stored');
  assert.equal(resolveLocale('?lang=ar', 'en'), 'ar', 'the link wins over a stored choice');
  assert.equal(resolveLocale('', 'en'), 'en', 'a page with no parameter keeps the choice');
  assert.equal(resolveLocale('?filter=late', 'en'), 'en', 'another parameter is not a language');
  assert.equal(resolveLocale('', null), 'ar', 'a fresh session still lands in Arabic');
  assert.equal(resolveLocale('?lang=fr', null), 'ar', 'a language we do not have falls through');
  assert.equal(resolveLocale('?lang=fr', 'en'), 'en', 'and falls through to the stored choice');
});

test('the default is Arabic, and the stored key is the one the app already used', () => {
  assert.equal(DEFAULT_LOCALE, 'ar');
  assert.equal(LOCALE_STORAGE_KEY, 'marketak.vendor.locale');
});

test('a chosen language is written into the query string and kept on a reload', () => {
  assert.equal(localeInSearch('', 'en'), '?lang=en');
  assert.equal(localeInSearch('?lang=ar', 'en'), '?lang=en', 'the old language is replaced');
  assert.equal(localeInSearch('?lang=en', 'en'), '?lang=en', 'choosing again changes nothing');
  assert.equal(
    localeInSearch('?count=20&lang=ar', 'en'),
    '?count=20&lang=en',
    'the screen keeps its own parameters',
  );
});
