// The choices editor's model: what the vendor is typing, what is wrong with it,
// and the jsonb an approval queues.
//
// The database already enforces most of this (0168 refuses a nameless group, a
// group with no options, a price that is not whole piasters, and a bound past
// the number of options), and 0171 refuses the same shape before the row is
// written. Two things it does not catch are caught here, because a proposal
// that reaches the admin should be one the resolver can actually sell:
//   * a minimum above one on a 'choice' group: 0164 reads a choice group's
//     maximum as 1, so nobody could ever satisfy that group;
//   * a bound above the number of options in the group (0168 refuses it at
//     approval, which is the admin discovering the vendor's mistake).
import type { ItemOptionGroup } from '../../menu/domain/itemOptions.ts';

/** One option as the vendor is typing it. */
export interface OptionDraft {
  /** Identity inside the form only; never sent. */
  key: string;
  nameAr: string;
  nameEn: string;
  /** The add-on in pounds, exactly as typed. */
  price: string;
  available: boolean;
}

/** One group as the vendor is typing it. */
export interface OptionGroupDraft {
  key: string;
  nameAr: string;
  nameEn: string;
  kind: 'choice' | 'extra';
  /** As typed; blank means 0. */
  minSelect: string;
  /** As typed; blank means no cap. Ignored for a 'choice' group, which is 1. */
  maxSelect: string;
  options: OptionDraft[];
}

let draftCounter = 0;

/** A fresh key for a row the vendor just added. Stable while the sheet is open. */
export function optionDraftKey(prefix: string): string {
  draftCounter += 1;
  return `${prefix}-${draftCounter}`;
}

/** Piasters as the text a vendor edits, the way the item sheet writes a price. */
export function priceDraftText(piasters: number): string {
  const pounds = Math.floor(piasters / 100);
  const rest = piasters % 100;
  if (rest === 0) return String(pounds);
  return `${pounds}.${String(rest).padStart(2, '0').replace(/0$/, '')}`;
}

export function optionGroupDraft(group: ItemOptionGroup): OptionGroupDraft {
  return {
    key: optionDraftKey('group'),
    nameAr: group.nameAr,
    nameEn: group.nameEn,
    kind: group.kind,
    minSelect: String(group.minSelect),
    maxSelect: group.maxSelect === null ? '' : String(group.maxSelect),
    options: group.options.map((option) => ({
      key: optionDraftKey('option'),
      nameAr: option.nameAr,
      nameEn: option.nameEn,
      price: priceDraftText(option.pricePiasters),
      available: option.available,
    })),
  };
}

export function optionDrafts(groups: ItemOptionGroup[]): OptionGroupDraft[] {
  return groups.map(optionGroupDraft);
}

export function newOptionDraft(): OptionDraft {
  return { key: optionDraftKey('option'), nameAr: '', nameEn: '', price: '', available: true };
}

/** A group the vendor just added: one answer, one empty option to fill in. */
export function newOptionGroupDraft(): OptionGroupDraft {
  return {
    key: optionDraftKey('group'),
    nameAr: '',
    nameEn: '',
    kind: 'choice',
    minSelect: '1',
    maxSelect: '',
    options: [newOptionDraft()],
  };
}

/**
 * A problem with one row of the form. The keys let the editor mark the field
 * the vendor has to fix instead of only saying that something is wrong.
 */
export type OptionProblemCode =
  | 'groupNameMissing'
  | 'noOptions'
  | 'minBad'
  | 'minAboveOne'
  | 'maxBad'
  | 'minAboveMax'
  | 'boundsAboveCount'
  | 'minAboveAvailable'
  | 'optionNameMissing'
  | 'duplicateName'
  | 'priceBad'
  | 'priceNegative';

export interface OptionProblem {
  code: OptionProblemCode;
  groupKey: string;
  optionKey?: string;
  /** The name the option clashes with, for a duplicate inside one group. */
  conflict?: string;
}

/**
 * A whole number typed into a count field, or null when it is not one. Arabic
 * digits and a decimal comma are read the way the add-on field reads them, so ٢
 * means two in a bound exactly as it does in a price.
 */
function wholeNumber(text: string): number | null {
  // Arabic-Indic and Persian digits, and the Arabic decimal comma, are read the
  // way the add-on field reads them (the same rule as lib/format, written here
  // because this file is loaded by tests without the app's import alias)
  const trimmed = text
    .replace(/[\u0660-\u0669]/g, (digit) => String(digit.charCodeAt(0) - 0x0660))
    .replace(/[\u06f0-\u06f9]/g, (digit) => String(digit.charCodeAt(0) - 0x06f0))
    .replace(/[\u066b\u066c٬,]/g, '')
    .trim();
  if (trimmed === '') return null;
  return /^\d+$/.test(trimmed) ? Number(trimmed) : null;
}

/** Folded the way menu_search_key folds: أ إ آ are ا, ة is ه, ى is ي. */
function folded(text: string): string {
  return text
    .trim()
    .toLowerCase()
    .replace(/[أإآ]/g, 'ا')
    .replace(/ة/g, 'ه')
    .replace(/ى/g, 'ي');
}

/**
 * Every problem with the form, in the order the vendor reads it. Empty means
 * the proposal may be sent. `parsePrice` is the dashboard's one price reader, so
 * a price typed here means what it means everywhere else.
 */
export function optionProblems(
  groups: OptionGroupDraft[],
  parsePrice: (text: string) => number | null,
): OptionProblem[] {
  const problems: OptionProblem[] = [];
  for (const group of groups) {
    if (group.nameAr.trim() === '' && group.nameEn.trim() === '') {
      problems.push({ code: 'groupNameMissing', groupKey: group.key });
    }
    if (group.options.length === 0) {
      // bounds have nothing to be bounded by, so this is the only problem said
      problems.push({ code: 'noOptions', groupKey: group.key });
      continue;
    }
    const count = group.options.length;
    // A switched-off option can come back, so the most a customer picks is
    // measured against every option in the group. The least is measured against
    // the ones on sale today: a required group with every option switched off
    // would be approved (0168 counts options, not available ones) and then
    // refuse every selection with group_min (0164).
    const available = group.options.filter((option) => option.available).length;
    const min = group.minSelect.trim() === '' ? 0 : wholeNumber(group.minSelect);
    if (min === null) problems.push({ code: 'minBad', groupKey: group.key });
    if (group.kind === 'choice') {
      // a one-answer group's maximum is not the vendor's to type: the server
      // reads it as 1 (0164), so only the minimum can be wrong here
      if (min !== null && min > 1) problems.push({ code: 'minAboveOne', groupKey: group.key });
      if (min !== null && min > count) problems.push({ code: 'boundsAboveCount', groupKey: group.key });
      if (min !== null && min > available) problems.push({ code: 'minAboveAvailable', groupKey: group.key });
    } else {
      const max = group.maxSelect.trim() === '' ? null : wholeNumber(group.maxSelect);
      if (group.maxSelect.trim() !== '' && (max === null || max < 1)) {
        problems.push({ code: 'maxBad', groupKey: group.key });
      }
      if (min !== null && max !== null && max < min) {
        problems.push({ code: 'minAboveMax', groupKey: group.key });
      }
      if ((min !== null && min > count) || (max !== null && max > count)) {
        problems.push({ code: 'boundsAboveCount', groupKey: group.key });
      }
      if (min !== null && min > available) {
        problems.push({ code: 'minAboveAvailable', groupKey: group.key });
      }
    }
    const seenAr = new Map<string, string>();
    const seenEn = new Map<string, string>();
    for (const option of group.options) {
      const ar = folded(option.nameAr);
      const en = folded(option.nameEn);
      const clash = (ar !== '' ? seenAr.get(ar) : undefined) ?? (en !== '' ? seenEn.get(en) : undefined) ?? null;
      if (ar === '' && en === '') {
        problems.push({ code: 'optionNameMissing', groupKey: group.key, optionKey: option.key });
      } else if (clash !== null) {
        // named, so the vendor knows which row to change rather than guessing
        problems.push({ code: 'duplicateName', groupKey: group.key, optionKey: option.key, conflict: clash });
      }
      if (ar !== '') seenAr.set(ar, option.nameAr.trim());
      if (en !== '') seenEn.set(en, option.nameEn.trim());
      const typed = option.price.trim();
      if (typed.startsWith('-')) {
        problems.push({ code: 'priceNegative', groupKey: group.key, optionKey: option.key });
      } else if (parsePrice(typed) === null) {
        problems.push({ code: 'priceBad', groupKey: group.key, optionKey: option.key });
      }
    }
  }
  return problems;
}

function namePayload(ar: string, en: string): Record<string, string> {
  const name: Record<string, string> = {};
  if (ar.trim() !== '') name.ar = ar.trim();
  if (en.trim() !== '') name.en = en.trim();
  return name;
}

/**
 * The jsonb 0168 reads: `[{name, kind, min_select, max_select, options:[...]}]`,
 * in the order the vendor put the groups and options in, because that order is
 * the sort_order the customer sees.
 */
export function optionGroupsPayload(
  groups: OptionGroupDraft[],
  parsePrice: (text: string) => number | null,
): Array<Record<string, unknown>> {
  return groups.map((group) => {
    const min = group.minSelect.trim() === '' ? 0 : (wholeNumber(group.minSelect) ?? 0);
    const max =
      group.kind === 'choice'
        ? 1
        : group.maxSelect.trim() === ''
          ? null
          : (wholeNumber(group.maxSelect) ?? null);
    return {
      name: namePayload(group.nameAr, group.nameEn),
      kind: group.kind,
      min_select: min,
      max_select: max,
      options: group.options.map((option) => ({
        name: namePayload(option.nameAr, option.nameEn),
        price: parsePrice(option.price.trim()) ?? 0,
        is_available: option.available,
      })),
    };
  });
}

/** The same payload built from what is live now, so "nothing changed" is a comparison. */
export function liveGroupsPayload(groups: ItemOptionGroup[]): Array<Record<string, unknown>> {
  return groups.map((group) => ({
    name: namePayload(group.nameAr, group.nameEn),
    kind: group.kind,
    min_select: group.minSelect,
    max_select: group.kind === 'choice' ? 1 : group.maxSelect,
    options: group.options.map((option) => ({
      name: namePayload(option.nameAr, option.nameEn),
      price: option.pricePiasters,
      is_available: option.available,
    })),
  }));
}

export interface OptionsEdit {
  /** The groups to send, or null when there is nothing to send. */
  groups: Array<Record<string, unknown>> | null;
  problems: OptionProblem[];
  /** False when the form still says what the live item says. */
  changed: boolean;
}

/**
 * The proposal for one item's choices, or the reasons there is none. Nothing is
 * sent while a problem stands, and an untouched form sends nothing: a vendor
 * cannot withdraw a pending row, so a proposal that changes nothing would only
 * sit in the admin's queue.
 */
export function optionsEdit(
  drafts: OptionGroupDraft[],
  live: ItemOptionGroup[],
  parsePrice: (text: string) => number | null,
): OptionsEdit {
  const problems = optionProblems(drafts, parsePrice);
  if (problems.length > 0) return { groups: null, problems, changed: true };
  const groups = optionGroupsPayload(drafts, parsePrice);
  const changed = JSON.stringify(groups) !== JSON.stringify(liveGroupsPayload(live));
  return { groups: changed ? groups : null, problems: [], changed };
}
