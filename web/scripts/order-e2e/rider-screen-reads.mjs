// Real PostgREST reads of the two rider-screen data sources. This is the
// server tier, never evidence that a phone rendered or authenticated.
import { rpc, table } from './http.mjs';
import { report } from './report.mjs';

export async function checkRiderScreens({ riderToken, riderId, adminToken,
  customerToken, phase }, io = { rpc, table, report }) {
  const { rpc, table, report } = io;
  const prefix = `RIDER-SCREENS ${phase}`;
  const statement = await rpc('rider_statement', { p_limit: 30, p_before: null }, riderToken);
  const ledger = await table('ledger_entries',
    `select=id,entry_type,amount&account_type=eq.rider&account_id=eq.${riderId}&order=id.desc`, adminToken);
  const expected = Array.isArray(ledger.data) ? ledger.data : null;
  const got = statement.data;
  report(`${prefix}: statement RPC reads the caller's complete balance`,
    statement.status === 200 && ledger.status === 200 && expected !== null
      && Number(got?.balance) === expected.reduce((n, r) => n + Number(r.amount), 0),
    `statement http ${statement.status}, ledger http ${ledger.status}`);
  const profile = await table('users',
    `select=display_name,phone,deletion_requested_at&id=eq.${riderId}`, riderToken);
  const profileAdmin = await table('users',
    `select=display_name,phone,deletion_requested_at&id=eq.${riderId}`, adminToken);
  report(`${prefix}: rider reads exactly the profile fields the app reads`,
    profile.status === 200 && profileAdmin.status === 200
      && profile.data?.length === 1 && profileAdmin.data?.length === 1
      && JSON.stringify(profile.data[0]) === JSON.stringify(profileAdmin.data[0]),
    `rider http ${profile.status}, admin http ${profileAdmin.status}`);
  const allProfiles = await table('users', 'select=id', riderToken);
  report(`${prefix}: rider cannot read another person's profile`,
    allProfiles.status === 200 && allProfiles.data?.length === 1
      && allProfiles.data[0].id === riderId,
    `http ${allProfiles.status}, visible profiles ${allProfiles.data?.length}`);
  const ownLedger = await table('ledger_entries',
    `select=id,account_id,account_type,amount&account_type=eq.rider&order=id.desc`, riderToken);
  report(`${prefix}: direct ledger RLS reveals only this rider's rows`,
    ownLedger.status === 200 && Array.isArray(ownLedger.data)
      && ownLedger.data.every((r) => r.account_id === riderId && r.account_type === 'rider')
      && expected !== null && ownLedger.data.length === expected.length,
    `http ${ownLedger.status}, visible ledger rows ${ownLedger.data?.length}`);
  // Read the actual 30-row server page until exhausted. This validates however
  // many rows exist; it does NOT manufacture a >30-row case or claim one ran.
  const pages = [];
  let cursor = null;
  let complete = false;
  for (let i = 0; i < 100; i++) {
    const result = await rpc('rider_statement', { p_limit: 30, p_before: cursor }, riderToken);
    if (result.status !== 200 || !Array.isArray(result.data?.rows)
      || Number(result.data.balance) !== Number(got?.balance)) break;
    const rows = result.data.rows;
    if (rows.length > 30) break;
    pages.push(...rows);
    if (rows.length < 30) { complete = true; break; }
    const next = rows.at(-1).id;
    if (next === cursor) break;
    cursor = next;
  }
  report(`${prefix}: statement pages exactly match admin ledger ids and amounts`,
    complete && expected !== null && pages.length === expected.length
      && pages.every((r, i) => Number(r.id) === Number(expected[i].id)
        && Number(r.amount) === Number(expected[i].amount)
        && r.entry_type === expected[i].entry_type),
    `rows ${pages.length}, complete ${complete}, over-30 case ${pages.length > 30 ? 'exercised' : 'NOT exercised'}`);
  const anonymous = await rpc('rider_statement', { p_limit: 30, p_before: null });
  const customer = await rpc('rider_statement', { p_limit: 30, p_before: null }, customerToken);
  report(`${prefix}: anonymous and customer cannot call the rider statement`,
    anonymous.status >= 400 && customer.status >= 400,
    `anonymous http ${anonymous.status}, customer http ${customer.status}`);
}
