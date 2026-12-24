import assert from 'node:assert/strict';
import { readdirSync, readFileSync } from 'node:fs';
import { join } from 'node:path';
import { test } from 'node:test';
import {
  DIFF_KEY_LABELS,
  DIFF_NULL_FALLBACK,
  describeDiff,
} from '../src/features/admin-audit/domain/audit.ts';
import { enAudit } from '../src/i18n/en-audit.ts';
import { arAudit } from '../src/i18n/ar-audit.ts';

/**
 * Every diff key the database can write has a label, in both languages.
 *
 * The test that used to guard this checked two sample keys and passed while ten
 * real ones had no label, so a vendor action read `rider_id: 8f2c…` inside an
 * Arabic sentence. A hand-written list of keys would fail the same way - it is
 * written once and never again. So this reads the migrations: every
 * `insert into audit_log` statement in supabase/migrations, the diff argument it
 * passes, and the keys inside its `jsonb_build_object`. Add a key to any admin
 * function without a label and this fails by name.
 *
 * The audit screen shows every row in audit_log, not only the actions the filter
 * knows, so the keys are gathered from every function that writes one, not just
 * the newest.
 */
const MIGRATIONS = join(process.cwd(), '..', 'supabase', 'migrations');

/** The argument list of the call whose '(' sits at `open`, split at its own commas. */
function callArgs(text: string, open: number): string[] {
  const out: string[] = [];
  let depth = 0;
  let current = '';
  for (let i = open; i < text.length; i += 1) {
    const char = text[i];
    if (char === '(') {
      depth += 1;
      if (depth === 1) continue;
    } else if (char === ')') {
      depth -= 1;
      if (depth === 0) {
        out.push(current.trim());
        return out;
      }
    } else if (char === ',' && depth === 1) {
      out.push(current.trim());
      current = '';
      continue;
    }
    current += char;
  }
  return out;
}

/** The keys of a jsonb_build_object call: its arguments alternate key, value. */
function builtKeys(args: string[]): string[] {
  const keys: string[] = [];
  for (let i = 0; i < args.length; i += 2) {
    const literal = /^'([^']+)'$/.exec(args[i] ?? '');
    if (literal) keys.push(literal[1] as string);
  }
  return keys;
}

/**
 * A diff the test cannot read statically, with the keys it can carry. A patch
 * object sent by the caller is the one shape that cannot be enumerated, so it is
 * declared here rather than silently skipped: a new statement like it fails the
 * test until someone says what it writes.
 */
const DECLARED_DIFFS: Record<string, string[]> = {
  admin_update_promo: [
    'code',
    'applies_to',
    'discount_type',
    'value',
    'max_discount',
    'total_limit',
    'starts_at',
    'expires_at',
    'reuse_mode',
  ],
  // 0204: revoking a code writes a null diff - there is nothing to compare, the
  // row says who did it and which code. An empty key list is the declaration.
  role_code_revoked: [],
  // 0238: an edit builds its diff into a variable first, because the same object
  // is tested for being empty before it is written
  admin_edit_vendor: [
    'type_code',
    'old_type_code',
    'delivery_mode',
    'old_delivery_mode',
    'name_ar',
    'old_name_ar',
    'name_en',
    'old_name_en',
    // 0316: the auto-confirm flag
    'auto_confirm',
    'old_auto_confirm',
  ],
};

interface AuditWrite {
  action: string;
  file: string;
  keys: string[];
  readable: boolean;
}

function auditWrites(): AuditWrite[] {
  const writes: AuditWrite[] = [];
  const files = readdirSync(MIGRATIONS).filter((name) => name.endsWith('.sql'));
  for (const file of files) {
    const text = readFileSync(join(MIGRATIONS, file), 'utf8');
    for (const statement of text.match(/insert into audit_log[\s\S]*?;/g) ?? []) {
      const valuesAt = statement.indexOf('values');
      if (valuesAt === -1) continue;
      const args = callArgs(statement, statement.indexOf('(', valuesAt));
      const action = /^'([^']+)'$/.exec(args[1] ?? '')?.[1] ?? `unreadable action in ${file}`;
      const diff = args[4] ?? '';
      const call = diff.indexOf('jsonb_build_object(');
      const readable = call !== -1;
      const keys = readable
        ? builtKeys(callArgs(diff, call + 'jsonb_build_object'.length))
        : (DECLARED_DIFFS[action] ?? []);
      writes.push({ action, file, keys, readable });
    }
  }
  return writes;
}

const WRITES = auditWrites();
const WRITTEN_KEYS = new Set(WRITES.flatMap((write) => write.keys));

test('the migrations were actually read: the trail writes keys we know about', () => {
  assert.ok(WRITES.length > 10, `only ${WRITES.length} audit writes found in ${MIGRATIONS}`);
  assert.ok(WRITTEN_KEYS.has('rider_id'));
  assert.ok(WRITTEN_KEYS.has('vendor_id'), 'the unlink writes vendor_id');
});

test('every diff key an admin action can write has a label', () => {
  const missing: string[] = [];
  for (const write of WRITES) {
    if (!write.readable && !DECLARED_DIFFS[write.action]) {
      missing.push(`${write.action} (${write.file}): the diff is not a jsonb_build_object, declare its keys`);
      continue;
    }
    for (const key of write.keys) {
      if (!(key in DIFF_KEY_LABELS)) missing.push(`${key} <- ${write.action}`);
    }
  }
  assert.deepEqual(missing, [], `diff keys with no label: ${missing.join(', ')}`);
});

test('every diff key label exists in English and in Arabic', () => {
  for (const [key, labelKey] of Object.entries(DIFF_KEY_LABELS)) {
    assert.ok((enAudit[labelKey] ?? '').trim() !== '', `en is missing ${labelKey} (diff key ${key})`);
    assert.ok((arAudit[labelKey] ?? '').trim() !== '', `ar is missing ${labelKey} (diff key ${key})`);
  }
});

test('no label is left behind by a key nothing writes any more', () => {
  const dead = Object.keys(DIFF_KEY_LABELS).filter((key) => !WRITTEN_KEYS.has(key));
  assert.deepEqual(dead, [], `labelled keys no migration writes: ${dead.join(', ')}`);
});

test('an unlink row says there is no vendor instead of dropping the key', () => {
  const pairs = describeDiff({ rider_id: 'u-1', vendor_id: null });
  assert.deepEqual(
    pairs.map((pair) => pair.key),
    ['rider_id', 'vendor_id'],
    'the null vendor keeps its key: it is the whole content of the unlink',
  );
  const vendor = pairs[1];
  assert.equal(vendor?.keyLabelKey, 'admin.audit.key.vendor_id');
  assert.equal(vendor?.valueLabelKey, 'admin.audit.none.vendor_id');
  assert.equal(enAudit['admin.audit.none.vendor_id'], 'No vendor');
  assert.ok((arAudit['admin.audit.none.vendor_id'] ?? '').trim() !== '');
});

test('any other null value reads as a word, not as a blank', () => {
  const pairs = describeDiff({ old: null, new: '12' });
  assert.equal(pairs[0]?.valueLabelKey, DIFF_NULL_FALLBACK);
  assert.ok((enAudit[DIFF_NULL_FALLBACK] ?? '').trim() !== '');
  assert.ok((arAudit[DIFF_NULL_FALLBACK] ?? '').trim() !== '');
  assert.equal(pairs[1]?.value, '12');
});
