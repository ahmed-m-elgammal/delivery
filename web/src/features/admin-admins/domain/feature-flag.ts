// The admin invite screen ships only in a build whose project has the
// invite-admin function deployed. The test dashboard sets
// NEXT_PUBLIC_ADMIN_INVITE=1; production does not, so the nav row and the page
// stay out of the production build instead of offering a button that answers 404.
//
// It is read at build time, like the Supabase client values, so a build cannot
// change its mind at runtime.
export const adminInviteEnabled = process.env.NEXT_PUBLIC_ADMIN_INVITE === '1';
