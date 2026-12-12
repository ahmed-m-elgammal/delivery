// Each problem the choices editor can raise, and the sentence the vendor reads
// for it. One map, so a new problem code cannot be added without a message.
import type { OptionProblem, OptionProblemCode } from '../domain/optionDrafts';

const KEYS: Record<OptionProblemCode, string> = {
  groupNameMissing: 'opt.problem.groupNameMissing',
  noOptions: 'opt.problem.noOptions',
  minBad: 'opt.problem.minBad',
  minAboveOne: 'opt.problem.minAboveOne',
  maxBad: 'opt.problem.maxBad',
  minAboveMax: 'opt.problem.minAboveMax',
  boundsAboveCount: 'opt.problem.boundsAboveCount',
  optionNameMissing: 'opt.problem.optionNameMissing',
  duplicateName: 'opt.problem.duplicateName',
  minAboveAvailable: 'opt.problem.minAboveAvailable',
  priceBad: 'opt.problem.priceBad',
  priceNegative: 'opt.problem.priceNegative',
};

/** The sentence for one code, in the reader's language. */
export function optionProblemText(
  t: (key: string, vars?: Record<string, string | number>) => string,
  code: OptionProblemCode,
  vars?: Record<string, string | number>,
): string {
  return t(KEYS[code], vars);
}

/**
 * The first problem on one field, as a sentence, or undefined when the field is
 * fine. `optionKey` narrows the search to one option's fields.
 */
export function fieldProblem(
  t: (key: string, vars?: Record<string, string | number>) => string,
  problems: OptionProblem[],
  groupKey: string,
  codes: OptionProblemCode[],
  optionKey?: string,
): string | undefined {
  const found = problems.find(
    (problem) =>
      problem.groupKey === groupKey &&
      codes.includes(problem.code) &&
      (optionKey === undefined || problem.optionKey === optionKey),
  );
  return found
    ? optionProblemText(t, found.code, found.conflict ? { option: found.conflict } : undefined)
    : undefined;
}
