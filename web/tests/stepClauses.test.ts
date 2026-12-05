// The board and the orders list print one clause per step, and the step codes
// come from the seeded status_steps table, not from a list in this repo's copy.
// So the copy is checked against the seed itself: a code the server can send
// with no clause family behind it fails here rather than printing a key on the
// board.
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { join } from 'node:path';
import { test } from 'node:test';
import { stepClause } from '../src/features/admin-ops/domain/counts-copy.ts';
import { arBoardPlain } from '../src/i18n/ar-board-plain.ts';
import { enBoardPlain } from '../src/i18n/en-board-plain.ts';

const SEED = join(process.cwd(), '..', 'supabase', 'migrations', '0005_status.sql');

/** Every distinct step code the seed inserts, across every flow. */
function seededCodes(): string[] {
  const sql = readFileSync(SEED, 'utf8');
  const rows = [...sql.matchAll(/^\s*\('([a-z_]+)',\s*'([a-z_]+)',\s*\d+,/gm)];
  assert.ok(rows.length > 0, 'the status_steps seed did not parse');
  return [...new Set(rows.map((row) => row[2]))];
}

test('every step code the seed can send has a clause in both languages', () => {
  const codes = seededCodes();
  assert.ok(codes.includes('delivered'), codes.join(','));
  for (const code of codes) {
    for (const category of ['one', 'two', 'few', 'many']) {
      const key = `admin.plain.step.${code}.${category}`;
      assert.ok(arBoardPlain[key], `ar ${key}`);
      assert.ok(enBoardPlain[key], `en ${key}`);
    }
  }
});

test('a code the copy does not know falls back to the generic clause', () => {
  const asked: string[] = [];
  const t = (key: string) => {
    asked.push(key);
    return key;
  };
  stepClause(t, 'ar', 3, 'a_code_that_is_not_seeded');

  assert.ok(asked.length > 0, 'the clause never reached the dictionary');
  assert.ok(
    asked.every((key) => key.startsWith('admin.plain.step.unplaced')),
    `asked for ${asked.join(', ')}`,
  );
});

test('a known code asks for its own clause', () => {
  const asked: string[] = [];
  const t = (key: string) => {
    asked.push(key);
    return key;
  };
  stepClause(t, 'ar', 3, 'preparing');

  assert.ok(
    asked.every((key) => key.startsWith('admin.plain.step.preparing')),
    `asked for ${asked.join(', ')}`,
  );
});
