// End-to-end cycle on the Supabase test project, using the app's own code:
// vendor imports Pizza Corner's real menu -> items wait as pending -> the
// customer side sees nothing -> admin approves -> the customer side reads the
// live menu. Every step prints what was observed. Exits 1 if any expectation
// fails. Secrets stay in the environment and are never printed.
import { readFileSync } from 'node:fs';
import { createClient, type SupabaseClient } from '@supabase/supabase-js';
import { parseDelimited } from '../src/features/menu-import/domain/csv.ts';
import { previewImport } from '../src/features/menu-import/domain/importRows.ts';
import { createSupabaseMenuImportRepository } from '../src/features/menu-import/data/menu-import-repository.ts';
import { createSupabaseMenuApprovalsRepository } from '../src/features/menu-approvals/data/menu-approvals-repository.ts';

const need = (name: string): string => {
  const value = process.env[name];
  if (!value) throw new Error(`missing ${name}`);
  return value;
};
const url = need('SUPABASE_URL');
const key = need('SUPABASE_PUBLISHABLE_KEY');
const SLUG = 'pizza-corner-cycle-test';
const SHEET = new URL('../tests/fixtures/menus/pizzacorner.csv', import.meta.url);

let failures = 0;
function report(step: string, ok: boolean, observed: string) {
  if (!ok) {
    failures += 1;
    // A GitHub annotation can be read without a token and the run log cannot, so
    // a red nightly names the step that failed rather than only the job. An
    // annotation is one line, so any newline a message carries is flattened.
    console.log(`::error title=cycle step::${step} - ${observed}`.replace(/\r?\n/g, ' '));
  }
  console.log(`${ok ? 'PASS' : 'FAIL'} | ${step} | ${observed}`);
}
const fresh = (): SupabaseClient => createClient(url, key, { auth: { persistSession: false, autoRefreshToken: false } });
const errText = (e: { code?: string; message?: string } | null) => (e ? `${e.code ?? '?'} ${e.message ?? ''}`.trim() : 'none');

async function signIn(email: string, password: string): Promise<SupabaseClient> {
  const client = fresh();
  const { error } = await client.auth.signInWithPassword({ email, password });
  if (error) throw new Error(`sign-in failed (${error.code ?? error.status})`);
  return client;
}

// what a customer sees: live items and variants of the test vendor
async function liveMenu(client: SupabaseClient, vendorId: string) {
  const items = await client.from('items').select('id, name').eq('vendor_id', vendorId);
  const variants = await client.from('item_variants').select('price, items!inner(vendor_id)').eq('items.vendor_id', vendorId);
  return { items, variants };
}

const preview = previewImport(parseDelimited(readFileSync(SHEET, 'utf8')));
const expectedItems = preview.products.length;
const expectedVariants = preview.products.reduce((n, p) => n + p.variants.length, 0);
const expectedTotal = preview.products.reduce((n, p) => n + p.variants.reduce((m, v) => m + v.pricePiasters, 0), 0);
console.log(`sheet: ${expectedItems} items, ${expectedVariants} size rows, ${preview.errorCount} problem rows`);

// 0. the test vendor is visible to a customer (active)
const anon = fresh();
const vendorRow = await anon.from('vendors').select('id').eq('slug', SLUG).maybeSingle();
report('0 customer (publishable key only) can see the active test vendor', !!vendorRow.data, `id found: ${!!vendorRow.data}, error: ${errText(vendorRow.error)}`);
const vendorId = (vendorRow.data as { id: string } | null)?.id;
if (!vendorId) {
  console.log('stopping: the customer-side read of vendors failed, nothing else can be proven');
  process.exit(1);
}

// 1. vendor imports on their own session
const vendor = await signIn(need('CYCLE_VENDOR_EMAIL'), need('CYCLE_VENDOR_PASSWORD'));
const importRepo = createSupabaseMenuImportRepository(vendor);
const first = await importRepo.submit(preview.products).then(
  (r) => ({ r, e: null as string | null }),
  (e: { code?: string; message?: string }) => ({ r: null, e: e.code ?? e.message ?? 'error' }),
);
report('1 vendor import queues every item', first.r?.sent === expectedItems, first.r ? `sent ${first.r.sent} of ${expectedItems}, left out ${first.r.alreadyThere}` : `error ${first.e}`);

const pending = await vendor.from('item_edits').select('id', { count: 'exact', head: true }).eq('status', 'pending');
report('2 vendor reads their own pending queue back', pending.count === expectedItems, `pending rows ${pending.count}, error ${errText(pending.error)}`);

// 3. importing the same sheet again adds nothing
const again = await importRepo.submit(preview.products).then(
  (r) => ({ r, e: null as string | null }),
  (e: { code?: string; message?: string }) => ({ r: null, e: e.code ?? e.message ?? 'error' }),
);
report('3 double submit is guarded', again.r?.sent === 0 && again.r.alreadyThere === expectedItems, again.r ? `sent ${again.r.sent}, left out ${again.r.alreadyThere}` : `error ${again.e}`);

// 4. the vendor cannot put an item live themselves, and cannot approve
const direct = await vendor.from('items').insert({ vendor_id: vendorId, name: { en: 'direct write' } });
report('4 vendor cannot write a live item directly', direct.error !== null, `error ${errText(direct.error)}`);
// 5. publishing needs an admin, asked of a session this test mints itself.
// It used to be asked of the fixture vendor, which made the check depend on that
// account holding no admin role. It held one (cycle-vendor@marketak.test is an
// approved admin on the test project), so this step approved the row instead of
// refusing it and then failed the two steps after it. An anonymous guest is
// authenticated and nothing else, no fixture can grant it a role, and it is the
// same session a customer browses with.
const pendingRow = await createSupabaseMenuApprovalsRepository(vendor)
  .listPending()
  .then((list) => list[0] ?? null, () => null);
const outsider = fresh();
const outsiderSession = await outsider.auth.signInAnonymously();
let refusal = 'guest sign-in failed';
if (!outsiderSession.error) {
  refusal = await createSupabaseMenuApprovalsRepository(outsider)
    .approve({ id: pendingRow?.id ?? '', kind: pendingRow?.kind ?? 'change' })
    .then(
      () => 'approved (BAD)',
      (e: { code?: string }) => e.code ?? 'error',
    );
  await outsider.auth.signOut();
}
report(
  '5 a session that is not an admin cannot approve a menu edit',
  pendingRow !== null && refusal === 'notAllowed',
  `refusal ${refusal}, pending row ${pendingRow ? 'present' : 'missing'}`,
);

// 6. before approval the customer side sees no items
const before = await liveMenu(anon, vendorId);
report('6 customer sees no items before approval', (before.items.data?.length ?? -1) === 0, `items ${before.items.data?.length}, error ${errText(before.items.error)}`);

// 6b. the vendor that submitted the edit cannot approve its own edit. This is
// the scenario the control exists for, and it is asked of the vendor's own
// session holding vendor_staff for the very vendor whose edit is pending. The
// guest in step 5 proves only that a stranger is refused: it would still pass
// if the rule ever allowed vendor_staff to approve its own menu, because a
// guest is neither. Kept after step 6 so that a fixture that wrongly succeeds
// here cannot disturb the "before approval" read, and it fails loudly instead
// of quietly approving a row, which is the whole point of the step.
const selfApproval = await createSupabaseMenuApprovalsRepository(vendor)
  .approve({ id: pendingRow?.id ?? '', kind: pendingRow?.kind ?? 'change' })
  .then(
    () => 'approved (BAD)',
    (e: { code?: string }) => e.code ?? 'error',
  );
report(
  '6b the vendor cannot approve its own menu edit',
  pendingRow !== null && selfApproval === 'notAllowed',
  `refusal ${selfApproval}, pending row ${pendingRow ? 'present' : 'missing'}`,
);

// 7. admin approves everything in the queue
const admin = await signIn(need('CYCLE_ADMIN_EMAIL'), need('CYCLE_ADMIN_PASSWORD'));
const approvals = createSupabaseMenuApprovalsRepository(admin);
const queue = await approvals.listPending().then((l) => ({ l, e: null as string | null }), (e: { code?: string }) => ({ l: [], e: e.code ?? 'error' }));
report('7a admin sees the vendor items in the queue', queue.l.length === expectedItems, `queue ${queue.l.length}, error ${queue.e}`);
let approved = 0;
let firstFailure = 'none';
for (const edit of queue.l) {
  try {
    await approvals.approve({ id: edit.id, kind: edit.kind });
    approved += 1;
  } catch (e) {
    if (firstFailure === 'none') firstFailure = (e as { code?: string }).code ?? 'error';
  }
}
report('7b admin approves all', approved === expectedItems, `approved ${approved}, first failure ${firstFailure}`);
const stale = queue.l[0];
if (stale) {
  const twice = await approvals.approve({ id: stale.id, kind: stale.kind }).then(() => 'approved again (BAD)', (e: { code?: string }) => e.code ?? 'error');
  report('8 approving the same row twice is refused', twice === 'gone', `result ${twice}`);
}

// 9. after approval the customer side reads the live menu, prices intact
const after = await liveMenu(anon, vendorId);
const total = (after.variants.data ?? []).reduce((n, v) => n + Number((v as { price: number }).price), 0);
report('9 customer (publishable key only) reads the live items', after.items.data?.length === expectedItems, `items ${after.items.data?.length}/${expectedItems}, error ${errText(after.items.error)}`);
report('10 customer reads every size with its price', after.variants.data?.length === expectedVariants && total === expectedTotal, `variants ${after.variants.data?.length}/${expectedVariants}, price sum ${total}/${expectedTotal} piasters`);

// 11. the same read as a guest session, which is what the mobile app uses
const guest = fresh();
const signedIn = await guest.auth.signInAnonymously();
if (signedIn.error) {
  report('11 guest session reads the live items', false, `guest sign-in failed ${errText(signedIn.error)}`);
} else {
  const guestMenu = await liveMenu(guest, vendorId);
  report('11 guest session reads the live items', guestMenu.items.data?.length === expectedItems, `items ${guestMenu.items.data?.length}/${expectedItems}, error ${errText(guestMenu.items.error)}`);
  await guest.auth.signOut();
}

console.log(failures === 0 ? 'CYCLE COMPLETE: every step passed' : `CYCLE FAILED: ${failures} step(s) did not pass`);
process.exit(failures === 0 ? 0 : 1);
