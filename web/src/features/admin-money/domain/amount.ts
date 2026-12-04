// Amounts typed by the admin are pounds with up to two decimals. They become
// integer piasters here by digit arithmetic, never by float maths, so 0.29
// can never turn into 28 piasters.
const AMOUNT = /^(\d{1,9})(?:[.,](\d{1,2}))?$/;

/** Piasters for a typed pound amount, or null when it is not a positive amount. */
export function parsePoundsToPiasters(input: string): number | null {
  const match = AMOUNT.exec(input.trim().replace(/\s/g, ''));
  if (!match) return null;
  const pounds = Number(match[1]);
  const piasters = Number((match[2] ?? '').padEnd(2, '0'));
  const total = pounds * 100 + piasters;
  return total > 0 ? total : null;
}

/** Pounds text to pre-fill "settle everything", from piasters. */
export function piastersToPoundsInput(piasters: number): string {
  const whole = Math.floor(piasters / 100);
  const rest = piasters % 100;
  return rest === 0 ? String(whole) : `${whole}.${String(rest).padStart(2, '0')}`;
}
