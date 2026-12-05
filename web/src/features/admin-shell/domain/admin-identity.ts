import { avatarSeed } from '../../../components/ui/person-initials.ts';

// The signed-in admin identity shown in the header. Fixture value for the
// screens-first build; the Supabase session and the admin role check replace
// it together (tasks.md 3.1). Data access is protected by the database rules
// (the is_admin checks in 0017), not by this screen.
export interface AdminIdentity {
  /** The users row id: what keeps the avatar's colour with the person. */
  id: string;
  nameAr: string;
  nameEn: string;
  initialAr: string;
  initialEn: string;
}

export const demoAdmin: AdminIdentity = {
  id: 'demo-admin',
  nameAr: 'علي ماكس',
  nameEn: 'Ali Max',
  initialAr: 'ع',
  initialEn: 'A',
};

/** The first letter of a name, for the avatar. Empty names give a dash. */
function initialOf(name: string): string {
  return Array.from(name.trim())[0]?.toUpperCase() ?? '-';
}

/**
 * Header identity from the users row's display name. One name serves both
 * languages: the table keeps a single display_name. A blank name gives null so
 * the header shows nothing wrong instead of someone else's name.
 */
export function identityFromName(displayName: string | null, id: string): AdminIdentity | null {
  const name = displayName?.trim() ?? '';
  if (name === '') return null;
  return { id, nameAr: name, nameEn: name, initialAr: initialOf(name), initialEn: initialOf(name) };
}

/**
 * The props the header's avatar draws with. One identity, one colour: the seed
 * is the users row id, never the name, because the name is a different string
 * in each language and would give the same admin two colours.
 */
export function adminAvatarProps(
  identity: AdminIdentity,
  locale: 'ar' | 'en',
): { initial: string; label: string; seed: string } {
  const label = locale === 'ar' ? identity.nameAr : identity.nameEn;
  return {
    initial: locale === 'ar' ? identity.initialAr : identity.initialEn,
    label,
    seed: avatarSeed(identity.id, label),
  };
}
