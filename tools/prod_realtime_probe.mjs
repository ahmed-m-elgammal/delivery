// Holds one anonymous Realtime subscription open so the production tenant
// attaches and starts consuming WAL. Prints every status change and any event.
import { createClient } from '@supabase/supabase-js';
const url = process.env.SUPABASE_PROD_URL, key = process.env.SUPABASE_PROD_PUBLISHABLE_KEY;
if (!url || !key) { console.log('NO_CLIENT_CONFIG'); process.exit(0); }
const sb = createClient(url, key, { realtime: { params: { eventsPerSecond: 5 } } });
const ch = sb.channel('prod-probe-' + Date.now())
  .on('postgres_changes', { event: '*', schema: 'public', table: 'orders' }, p => console.log('EVENT ' + JSON.stringify(p)))
  // SUBSCRIBED is not the point at which the backend streams: Supabase documents
  // a gap between the join and the replication listener being ready, and a write
  // made inside it is lost (Postgres Changes troubleshooting, step 6).
  .on('system', {}, p => {
    const m = p || {};
    if (m.extension === 'postgres_changes' && m.status === 'ok') console.log('READY system message');
  })
  .subscribe(s => console.log('STATUS ' + s));
const ms = Number(process.env.PROBE_MS || 45000);
setTimeout(async () => { console.log('DONE'); await sb.removeAllChannels(); process.exit(0); }, ms);
