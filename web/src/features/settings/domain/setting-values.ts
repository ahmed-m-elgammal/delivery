// Turning what an admin types into a setting value, and back. Pure functions:
// the screen's hook calls them, nothing here touches React or the network.
// Money is whole piasters: the field shows pounds, and the conversion splits the
// text instead of multiplying a float, so 0.29 never becomes 28.999.
import type { SettingDefinition, SettingValue } from './setting-definitions';

/** A choice is held as its text, a flag as a boolean, everything else as typed text. */
export type SettingDraft = string | boolean;

export type DraftError = 'required' | 'invalid' | 'range';

export type ParsedDraft = { ok: true; value: SettingValue } | { ok: false; error: DraftError };

const ARABIC_INDIC = '٠١٢٣٤٥٦٧٨٩';

/** Arabic-Indic digits and the Arabic decimal mark become the ones the code reads. */
export function normalizeTyped(text: string): string {
  return text
    .trim()
    .replace(/[٠-٩]/g, (digit) => String(ARABIC_INDIC.indexOf(digit)))
    .replace(/٫/g, '.')
    .replace(/٬|,/g, '');
}

function piastersToPoundsText(piasters: number): string {
  const pounds = Math.floor(piasters / 100);
  const rest = piasters % 100;
  if (rest === 0) return String(pounds);
  return `${pounds}.${String(rest).padStart(2, '0')}`;
}

export function toDraft(def: SettingDefinition, value: SettingValue | undefined): SettingDraft {
  if (def.kind === 'bool') return value === true;
  if (value === null || value === undefined) return '';
  if (def.kind === 'piasters' && typeof value === 'number') return piastersToPoundsText(value);
  return String(value);
}

function parsePounds(text: string): number | null {
  const match = /^(\d+)(?:\.(\d{1,2}))?$/.exec(text);
  if (!match) return null;
  return Number(match[1]) * 100 + Number((match[2] ?? '').padEnd(2, '0') || '0');
}

function withinBounds(def: SettingDefinition, value: number): boolean {
  return (def.min === undefined || value >= def.min) && (def.max === undefined || value <= def.max);
}

function parseNumeric(def: SettingDefinition, text: string): ParsedDraft {
  let value: number | null;
  if (def.kind === 'piasters') value = parsePounds(text);
  else if (def.kind === 'int') value = /^\d+$/.test(text) ? Number(text) : null;
  else value = /^\d+(\.\d+)?$/.test(text) ? Number(text) : null;
  if (value === null) return { ok: false, error: 'invalid' };
  if (!withinBounds(def, value)) return { ok: false, error: 'range' };
  return { ok: true, value };
}

/** A USSD template: both holes or it dials the wrong amount or the wrong wallet. */
const TEMPLATE_MAX = 120;

function parseTemplate(raw: string): ParsedDraft {
  const text = raw.trim();
  if (text === '') return { ok: false, error: 'required' };
  if (text.length > TEMPLATE_MAX || !text.includes('{price}') || !text.includes('{number}')) {
    return { ok: false, error: 'invalid' };
  }
  return { ok: true, value: text };
}

export function parseDraft(def: SettingDefinition, draft: SettingDraft): ParsedDraft {
  if (def.kind === 'bool') return { ok: true, value: draft === true };
  // a template is dialled as typed: no digit folding and no comma stripping,
  // which would change the string the phone sends
  if (def.kind === 'template') return parseTemplate(String(draft));
  const text = normalizeTyped(String(draft));
  if (text === '') return def.nullable ? { ok: true, value: null } : { ok: false, error: 'required' };
  if (def.kind === 'choice') {
    const found = def.options?.find((option) => String(option) === text);
    return found === undefined ? { ok: false, error: 'invalid' } : { ok: true, value: found };
  }
  if (def.kind === 'phone') {
    const phone = text.replace(/[\s-]/g, '');
    return /^\+?\d{7,15}$/.test(phone) ? { ok: true, value: phone } : { ok: false, error: 'invalid' };
  }
  return parseNumeric(def, text);
}

/** Bounds shown in an error line: pounds for money, the raw number otherwise. */
export function boundsText(def: SettingDefinition): { min: string; max: string } {
  const show = (n: number | undefined) =>
    n === undefined ? '' : def.kind === 'piasters' ? piastersToPoundsText(n) : String(n);
  return { min: show(def.min), max: show(def.max) };
}

export function sameValue(a: SettingValue | undefined, b: SettingValue | undefined): boolean {
  return (a ?? null) === (b ?? null);
}
