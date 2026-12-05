// People on a card are drawn as two initials on a colour that stays with them,
// so a column of names stops reading as one grey block. Both the letters and
// the colour are decided here, without a browser, so they can be tested.

/** How many avatar colours the shared Avatar can wear. */
export const AVATAR_HUES = 4;

/**
 * The initials of a name: the first letter of its first two words, with a
 * middle dot between them. One word gives one letter; Arabic keeps its own
 * letters, Latin is upper-cased. The dot is not decoration: two Arabic letters
 * set next to each other join into one glyph, so initials without a separator
 * read as a single fused letter.
 */
export function initialsOf(name: string): string {
  const words = name.trim().split(/\s+/).filter((word) => word !== '');
  if (words.length === 0) return '';
  const letters = words.slice(0, 2).map((word) => [...word][0] ?? '');
  return letters.join('·').toUpperCase();
}

/**
 * A stable colour for one person: the same name (and phone, when two people
 * share a name) always lands on the same hue, and the hue never leaves range.
 */
export function hueIndex(seed: string, hues: number = AVATAR_HUES): number {
  if (hues <= 0) return 0;
  let hash = 0;
  for (const char of seed.trim()) {
    hash = (hash * 31 + char.codePointAt(0)!) % 100_000_007;
  }
  return hash % hues;
}

/**
 * What keeps an avatar's colour with the identity rather than with a name: the
 * id when there is one, and the name only as a fallback. A localized name is
 * two different strings for one person, so seeding with it gives one person two
 * colours, one per language.
 */
export function avatarSeed(id: string | null | undefined, fallback: string): string {
  const trimmed = id?.trim() ?? '';
  return trimmed === '' ? fallback : trimmed;
}

/** The hue an avatar wears, from its seed. The Avatar draws with this, so a
 *  test can hold the decision without a browser. */
export function avatarHueIndex(seed: string | null | undefined, fallback: string): number {
  return hueIndex(avatarSeed(seed, fallback));
}
