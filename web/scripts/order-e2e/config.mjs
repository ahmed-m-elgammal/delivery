// Config for the order e2e: the environment it needs and the guard that keeps
// it on the test project. Imported by the entry point and by the leg modules.

export const need = (name) => {
  const v = process.env[name];
  if (!v) throw new Error(`missing ${name}`);
  return v;
};

export const URL = need('SUPABASE_URL').replace(/\/$/, '');
export const KEY = need('SUPABASE_PUBLISHABLE_KEY');
export const REF = need('SUPABASE_PROJECT_REF');
export const SLUG = process.env.E2E_VENDOR_SLUG || 'demo-marketak-kitchen';
export const PROMO = process.env.E2E_PROMO_CODE || 'E2E10';

// guards: this script writes orders, so it must be the test project, out loud
export function assertTestProject() {
  const host = URL.replace(/^https?:\/\//, '').split('/')[0];
  if (process.env.CYCLE_TEST_OK !== 'yes') throw new Error('refusing: set CYCLE_TEST_OK=yes for the test project only');
  if (/prod/i.test(host)) throw new Error('refusing: the URL looks like production');
  if (host !== `${REF}.supabase.co` && host !== `${REF}.supabase.in`) throw new Error('refusing: the URL host does not belong to SUPABASE_PROJECT_REF');
}
