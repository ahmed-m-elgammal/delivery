import assert from 'node:assert/strict';
import { readdirSync, readFileSync } from 'node:fs';
import { test } from 'node:test';
import { createMockSettingsRepository, DEMO_SETTINGS } from '../src/features/settings/data/mock-settings-repository.ts';
import {
  SETTING_DEFINITIONS,
  SETTING_GROUPS,
  definitionFor,
} from '../src/features/settings/domain/setting-definitions.ts';
import { failureFor } from '../src/features/settings/domain/settings-repository.ts';
import { normalizeTyped, parseDraft, toDraft } from '../src/features/settings/domain/setting-values.ts';
import { arSettings } from '../src/i18n/ar-settings.ts';
import { enSettings } from '../src/i18n/en-settings.ts';

const def = (key: string) => {
  const found = definitionFor(key);
  assert.ok(found, key);
  return found;
};

test('money is typed in pounds and saved as whole piasters, never through a float', () => {
  assert.deepEqual(parseDraft(def('base_delivery_fee'), '25'), { ok: true, value: 2500 });
  assert.deepEqual(parseDraft(def('base_delivery_fee'), '0.29'), { ok: true, value: 29 });
  assert.deepEqual(parseDraft(def('base_delivery_fee'), '25.5'), { ok: true, value: 2550 });
  assert.deepEqual(parseDraft(def('base_delivery_fee'), '19.99'), { ok: true, value: 1999 });
  assert.deepEqual(parseDraft(def('base_delivery_fee'), '1.234'), { ok: false, error: 'invalid' });
  assert.deepEqual(parseDraft(def('base_delivery_fee'), '-1'), { ok: false, error: 'invalid' });
  assert.deepEqual(parseDraft(def('base_delivery_fee'), '1001'), { ok: false, error: 'range' });
  assert.equal(toDraft(def('base_delivery_fee'), 2500), '25');
  assert.equal(toDraft(def('base_delivery_fee'), 2550), '25.50');
  assert.equal(toDraft(def('base_delivery_fee'), 5), '0.05');
});

test('Arabic-Indic digits and the Arabic decimal mark are read as numbers', () => {
  assert.equal(normalizeTyped(' ٢٢٫٥ '), '22.5');
  assert.deepEqual(parseDraft(def('commission_pct'), '٢٢٫٥'), { ok: true, value: 22.5 });
  assert.deepEqual(parseDraft(def('cancel_window_min'), '٥'), { ok: true, value: 5 });
});

test('whole-number settings refuse fractions and out of range values', () => {
  assert.deepEqual(parseDraft(def('vendor_alert_min'), '2.5'), { ok: false, error: 'invalid' });
  assert.deepEqual(parseDraft(def('vendor_alert_min'), '0'), { ok: false, error: 'range' });
  assert.deepEqual(parseDraft(def('vendor_alert_min'), '31'), { ok: false, error: 'range' });
  assert.deepEqual(parseDraft(def('vendor_alert_min'), 'two'), { ok: false, error: 'invalid' });
  assert.deepEqual(parseDraft(def('cancel_window_min'), '0'), { ok: true, value: 0 });
});

test('a required setting cannot be emptied, an optional one can', () => {
  assert.deepEqual(parseDraft(def('commission_pct'), ''), { ok: false, error: 'required' });
  assert.deepEqual(parseDraft(def('delivery_range_km'), '  '), { ok: true, value: null });
  assert.equal(toDraft(def('delivery_range_km'), null), '');
});

test('choices accept only their own options; the vendor cap is 3 or 5', () => {
  assert.deepEqual(parseDraft(def('max_vendors_per_cart'), '5'), { ok: true, value: 5 });
  assert.deepEqual(parseDraft(def('max_vendors_per_cart'), '4'), { ok: false, error: 'invalid' });
  assert.deepEqual(parseDraft(def('fee_formula'), 'compounding'), { ok: true, value: 'compounding' });
  assert.deepEqual(parseDraft(def('fee_formula'), 'Compounding'), { ok: false, error: 'invalid' });
});

test('flags are booleans and the phone number is digits with an optional plus', () => {
  assert.deepEqual(parseDraft(def('multi_vendor_cart_enabled'), false), { ok: true, value: false });
  assert.equal(toDraft(def('multi_vendor_cart_enabled'), true), true);
  assert.deepEqual(parseDraft(def('help_whatsapp_number'), '+20 100 000 0000'), { ok: true, value: '+201000000000' });
  assert.deepEqual(parseDraft(def('help_whatsapp_number'), 'call me'), { ok: false, error: 'invalid' });
});

test('server errors map to typed failures with the key the server named', () => {
  const invalid = failureFor({ message: 'update_settings:invalid_value:per_km_rate' });
  assert.equal(invalid.code, 'invalid_value');
  assert.equal(invalid.key, 'per_km_rate');
  assert.equal(failureFor({ code: '42501', message: 'only an admin can change settings' }).code, 'forbidden');
  assert.equal(failureFor({ message: 'boom' }).code, 'failed');
});

test('every setting on the screen has a rule in a migration, with the same bounds', () => {
  // rules are seeded by more than one migration: 0049 seeds most of them,
  // 0061 adds the branch prep-time pair and 0190 the branding allowance, so the
  // check reads every file that inserts one instead of only the first
  const migrations = new URL('../../supabase/migrations/', import.meta.url);
  const sql = readdirSync(migrations)
    .filter((file) => file.endsWith('.sql'))
    .map((file) => readFileSync(new URL(file, migrations), 'utf8'))
    .filter((text) => text.includes('insert into setting_rules'))
    .join('\n');
  for (const item of SETTING_DEFINITIONS) {
    const row = new RegExp(`\\('${item.key}', '(\\w+)', (\\S+), (\\S+), (null|'[^']*'), (true|false)\\)`).exec(sql);
    assert.ok(row, `${item.key} has no rule row`);
    assert.equal(row[1], item.kind, `${item.key} kind`);
    assert.equal(row[2].replace(',', ''), item.min === undefined ? 'null' : String(item.min), `${item.key} min`);
    assert.equal(row[3].replace(',', ''), item.max === undefined ? 'null' : String(item.max), `${item.key} max`);
    assert.equal(row[5] === 'true', item.nullable === true, `${item.key} nullable`);
    if (item.options) assert.deepEqual(JSON.parse(row[4].replaceAll("'", '')), item.options, `${item.key} options`);
  }
});

test('every default the demo shows is a legal value for its own setting', () => {
  for (const item of SETTING_DEFINITIONS) {
    assert.ok(item.key in DEMO_SETTINGS, `${item.key} has a demo default`);
    const parsed = parseDraft(item, toDraft(item, DEMO_SETTINGS[item.key]));
    assert.equal(parsed.ok, true, item.key);
  }
});

test('every setting and group has copy in both languages', () => {
  for (const dictionary of [enSettings, arSettings]) {
    for (const item of SETTING_DEFINITIONS) {
      assert.ok(dictionary[`admin.settings.s.${item.key}.label`], `${item.key} label`);
      assert.ok(dictionary[`admin.settings.s.${item.key}.hint`], `${item.key} hint`);
      for (const option of item.options ?? []) {
        if (typeof option === 'string') assert.ok(dictionary[`admin.settings.opt.${item.key}.${option}`], `${item.key}.${option}`);
      }
      if (item.unit !== 'none') assert.ok(dictionary[`admin.settings.unit.${item.unit}`], `unit ${item.unit}`);
    }
    for (const group of SETTING_GROUPS) {
      assert.ok(dictionary[`admin.settings.group.${group}.title`], group);
      assert.ok(dictionary[`admin.settings.group.${group}.hint`], group);
    }
  }
  assert.deepEqual(Object.keys(enSettings).sort(), Object.keys(arSettings).sort());
});

test('the demo store keeps a history of real changes only', async () => {
  const repository = createMockSettingsRepository();
  await repository.save({ commission_pct: 25, base_delivery_fee: 3000 });
  const values = await repository.load();
  assert.equal(values.base_delivery_fee, 3000);
  const history = await repository.history();
  assert.equal(history.length, 1);
  assert.equal(history[0].key, 'base_delivery_fee');
  assert.equal(history[0].oldValue, 2500);
});

test('the settings marked not live on the screen are the ones the check records', () => {
  // Two places know a setting is not live: the screen (so it stops promising an
  // effect) and tools/check_settings_read.py (so the build tolerates the key).
  // They must not drift, or the screen tells the truth while CI asks for the
  // opposite.
  const source = readFileSync(new URL('../../tools/check_settings_read.py', import.meta.url), 'utf8');
  const start = source.indexOf('NOT_LIVE = {');
  const block = source.slice(start, source.indexOf('}', start));
  const recorded = new Set([...block.matchAll(/'([a-z0-9_]+)':/g)].map((match) => match[1]));
  const onScreen = SETTING_DEFINITIONS.filter((def) => def.notLive === true).map((def) => def.key);

  assert.ok(onScreen.length > 0, 'the seven keys finding 4 named are marked not live');
  assert.deepEqual([...onScreen].sort(), [...recorded].sort());
});
