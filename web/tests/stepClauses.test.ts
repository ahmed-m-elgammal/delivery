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
import { statusCounts } from '../src/features/admin-orders/presentation/plain-orders.ts';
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

type Vars = Record<string, string | number>;
const reader = (dict: Record<string, string>) => (key: string, vars?: Vars) =>
  (dict[key] ?? key).replace(/\{(\w+)\}/g, (_whole, name: string) => String(vars?.[name] ?? `{${name}}`));
const ar = reader(arBoardPlain);
const en = reader(enBoardPlain);

/** What each step clause says at one, two, three and eleven. The .many branch is
 *  the singular («11 طلب جاهز»), which is right and is the one a later reader
 *  will try to "fix". */
const EXPECTED: Record<string, [string, string, string, string]> = {
  placed: ['طلب واحد جديد', 'طلبين جداد', '3 طلبات جديدة', '11 طلب جديد'],
  accepted: ['طلب واحد عند المحل', 'طلبين عند المحل', '3 طلبات عند المحل', '11 طلب عند المحل'],
  preparing: ['طلب واحد بيتجهز', 'طلبين بيتجهزوا', '3 طلبات بتتجهز', '11 طلب بيتجهز'],
  ready: ['طلب واحد جاهز', 'طلبين جاهزين', '3 طلبات جاهزة', '11 طلب جاهز'],
  ready_for_pickup: ['طلب واحد جاهز للطيار', 'طلبين جاهزين للطيار', '3 طلبات جاهزة للطيار', '11 طلب جاهز للطيار'],
  picked_up: ['طلب واحد مع الطيار', 'طلبين مع الطيار', '3 طلبات مع الطيار', '11 طلب مع الطيار'],
  collected: [
    'طلب واحد اتسلّم للعميل',
    'طلبين اتسلموا للعميل',
    '3 طلبات اتسلمت للعميل',
    '11 طلب اتسلّم للعميل',
  ],
  on_the_way: ['طلب واحد في الطريق', 'طلبين في الطريق', '3 طلبات في الطريق', '11 طلب في الطريق'],
  delivered: ['طلب واحد اتسلّم', 'طلبين اتسلّموا', '3 طلبات اتسلّموا', '11 طلب اتسلّم'],
  cancelled: ['طلب واحد اتلغى', 'طلبين اتلغوا', '3 طلبات اتلغت', '11 طلب اتلغى'],
  rejected: ['طلب واحد المحل رفضه', 'طلبين المحل رفضهم', '3 طلبات المحل رفضها', '11 طلب المحل رفضه'],
  unplaced: ['طلب واحد بحالة تانية', 'طلبين بحالة تانية', '3 طلبات بحالة تانية', '11 طلب بحالة تانية'],
};

test('every step clause reads right at one, two, three and eleven', () => {
  for (const [code, forms] of Object.entries(EXPECTED)) {
    [1, 2, 3, 11].forEach((count, index) => {
      assert.equal(stepClause(ar, 'ar', count, code), forms[index], `${code} at ${count}`);
    });
  }
});

test('the orders lead counts every row on the page, including an unknown status', () => {
  const steps = [{ code: 'placed', labelKey: 'admin.orders.step.placed' }];
  const rows = [
    { statusCode: 'placed' },
    { statusCode: 'something_the_seed_does_not_have' },
  ] as never[];
  const counts = statusCounts(rows, steps as never);

  assert.equal(counts.reduce((total, row) => total + row.count, 0), rows.length);
  const other = counts.find((row) => row.code === 'unplaced');
  assert.ok(other, counts.map((row) => row.code).join(','));
  assert.equal(other.labelKey, 'admin.board.otherStatus');
});
