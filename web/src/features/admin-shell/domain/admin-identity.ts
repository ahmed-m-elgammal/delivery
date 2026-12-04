// The signed-in admin identity shown in the header. Fixture value for the
// screens-first build; the Supabase session and the admin role check replace
// it together (tasks.md 3.1). Data access is protected by the database rules
// (the is_admin checks in 0017), not by this screen.
export interface AdminIdentity {
  nameAr: string;
  nameEn: string;
  initialAr: string;
  initialEn: string;
}

export const demoAdmin: AdminIdentity = {
  nameAr: 'علي ماكس',
  nameEn: 'Ali Max',
  initialAr: 'ع',
  initialEn: 'A',
};
