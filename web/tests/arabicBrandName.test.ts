// The brand is «ماركتك» everywhere. «مرتكت» is a different word that had reached
// six user-visible strings across three dictionary files, so the dictionaries get
// a check rather than a promise: a misspelled brand name does not respect file
// boundaries, and this is the cheapest place to catch the next one.
import assert from 'node:assert/strict';
import { readdirSync, readFileSync } from 'node:fs';
import { join } from 'node:path';
import { test } from 'node:test';

const I18N = join(process.cwd(), 'src', 'i18n');
const arabicFiles = readdirSync(I18N).filter((file) => /^ar(-[a-z0-9-]+)?\.ts$/.test(file));

test('the brand name is spelled one way in every Arabic dictionary', () => {
  const wrong: string[] = [];
  for (const file of arabicFiles) {
    readFileSync(join(I18N, file), 'utf8')
      .split('\n')
      .forEach((line, index) => {
        if (line.includes('مرتكت')) wrong.push(`${file}:${index + 1}`);
      });
  }
  assert.deepEqual(wrong, [], `«مرتكت» is not the brand; the app shows «ماركتك». Found in: ${wrong.join(', ')}`);
});

test('the brand name the screens show is still the one these files use', () => {
  const ar = readFileSync(join(I18N, 'ar.ts'), 'utf8');
  assert.match(ar, /'brand\.name': 'ماركتك'/);
});
