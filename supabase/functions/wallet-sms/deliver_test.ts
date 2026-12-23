import { assertEquals } from "@std/assert";
import { deliver } from "./deliver.ts";
import { gatewayId, type SendResult, type SmsRow } from "./gateway.ts";
import type { Store } from "./store.ts";

const row: SmsRow = {
  id: "9d2f0c1e-0000-4000-8000-000000000001",
  phone: "01012345678",
  order_code: "MK-7F3A2",
  amount_piasters: 500,
  attempts: 0,
  sim_number: 1,
  send_attempt: 1,
};

function fake(claimed: boolean, sent: SendResult, which: SmsRow = row) {
  const log = {
    finished: [] as string[],
    sends: 0,
    patch: {} as Record<string, unknown>,
    attempt: 0,
  };
  const store: Store = {
    row: () => Promise.resolve(which),
    claim: () => Promise.resolve(claimed),
    finish: (_id, state, patch, attempt) => {
      log.finished.push(state);
      log.patch = patch;
      log.attempt = attempt;
      return Promise.resolve();
    },
  };
  const send = () => {
    log.sends++;
    return Promise.resolve(sent);
  };
  return { store, log, send };
}

Deno.test("a queued message is sent once and marked sent", async () => {
  const f = fake(true, { ok: true, status: 202, body: "{}" });
  assertEquals((await deliver(row.id, f.store, f.send)).result, "sent");
  assertEquals(f.log.sends, 1);
  assertEquals(f.log.finished, ["sent"]);
});

Deno.test("a row somebody else already claimed is not sent", async () => {
  const f = fake(false, { ok: true, status: 202, body: "{}" });
  assertEquals((await deliver(row.id, f.store, f.send)).result, "skipped");
  assertEquals(f.log.sends, 0);
});

Deno.test("a refused send is recorded as failed, never as sent", async () => {
  const f = fake(true, { ok: false, status: 401, body: "unauthorized" });
  assertEquals((await deliver(row.id, f.store, f.send)).result, "failed");
  assertEquals(f.log.finished, ["failed"]);
});

Deno.test("a 409 is the same id already there, which is a send, not a failure", async () => {
  const f = fake(true, { ok: false, status: 409, body: '{"message":"duplicate id"}' });
  assertEquals((await deliver(row.id, f.store, f.send)).result, "sent");
  assertEquals(f.log.finished, ["sent"]);
});

Deno.test("a retried text goes out as its own message, and the row keeps that id", async () => {
  const retried: SmsRow = { ...row, send_attempt: 2 };
  const f = fake(true, { ok: true, status: 202, body: "{}" }, retried);
  assertEquals((await deliver(row.id, f.store, f.send)).result, "sent");
  // the id stored on the row is the one the report will name
  assertEquals(f.log.patch.gateway_message_id, gatewayId(row.id, 2));
  assertEquals(f.log.patch.gateway_message_id === gatewayId(row.id, 1), false);
  // and the write-back names the attempt it answered, so a late one writes nothing
  assertEquals(f.log.attempt, 2);
});
