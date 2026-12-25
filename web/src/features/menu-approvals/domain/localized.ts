// Reading a localized name out of jsonb that came back from PostgREST: anything
// missing or odd shows as blank, never as a thrown error, so one bad row cannot
// hide the rest of a queue.
export type LocalizedText = { ar?: string; en?: string };

export function text(value: unknown): LocalizedText {
  if (typeof value !== 'object' || value === null) return {};
  const source = value as Record<string, unknown>;
  const out: LocalizedText = {};
  if (typeof source.ar === 'string' && source.ar !== '') out.ar = source.ar;
  if (typeof source.en === 'string' && source.en !== '') out.en = source.en;
  return out;
}

/** The text in the reader's language, falling back to the other one. */
export function pick(value: LocalizedText | null, locale: 'ar' | 'en'): string {
  if (!value) return '';
  return (locale === 'ar' ? value.ar || value.en : value.en || value.ar) ?? '';
}
