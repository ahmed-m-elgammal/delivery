// The draft verdict decides whether a photo is shown as a menu at all, so it is
// checked here on every run: no model, no network, no Cloudflare account. A page
// that reads badly must never arrive looking like a menu with holes in it.

import assert from 'node:assert/strict';
import { draftVerdict, failureMessage } from '../src/verdict.ts';

const cases: Array<[string, () => void]> = [
  [
    'no rows at all is a failed draft, not an empty menu',
    () => {
      const verdict = draftVerdict({ items: 0 }, false);
      assert.equal(verdict.status, 'failed');
      assert.equal(verdict.needs_manual_entry, true);
      assert.match(verdict.message, /Add the items manually/);
    },
  ],
  [
    'a page that stopped early is partial and keeps its rows',
    () => {
      const verdict = draftVerdict({ items: 12 }, true);
      assert.equal(verdict.status, 'partial');
      assert.equal(verdict.needs_manual_entry, true);
      assert.match(verdict.message, /add the items that are missing/i);
    },
  ],
  [
    'a clean page is a draft nobody has to finish by hand',
    () => {
      const verdict = draftVerdict({ items: 30 }, false);
      assert.equal(verdict.status, 'draft');
      assert.equal(verdict.needs_manual_entry, false);
      assert.match(verdict.message, /admin approves/);
    },
  ],
  [
    'no rows and a stopped pass still reads as failed',
    () => {
      assert.equal(draftVerdict({ items: 0 }, true).status, 'failed');
    },
  ],
  [
    'a quota day tells the vendor what to do next',
    () => {
      assert.match(failureMessage('quota'), /Add the items manually/);
      assert.match(failureMessage('rate_limit'), /again/);
      assert.match(failureMessage('model_timeout'), /manually/);
      assert.match(failureMessage('not_enabled'), /manually/);
    },
  ],
];

let failed = 0;
for (const [name, run] of cases) {
  try {
    run();
    console.log(`PASS  ${name}`);
  } catch (error) {
    failed += 1;
    console.log(`FAIL  ${name} — ${(error as Error).message}`);
  }
}
console.log(`\n${cases.length - failed}/${cases.length} checks passed`);
if (failed > 0) process.exit(1);
