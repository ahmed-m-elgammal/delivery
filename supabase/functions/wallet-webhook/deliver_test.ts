import { assertEquals } from "@std/assert";
import { accept } from "./deliver.ts";
import { toDeliveryRows, toInboundRows } from "./envelope.ts";
import type { DeliveryRow, InboundRow } from "./envelope.ts";
import type { Store } from "./store.ts";

const MESSAGE =
  "تم استلام مبلغ 5 جنيه من رقم 01010073990 المسجل بإسم A على رقم محفظتك  01025846123. " +
  "رصيدك الحالي: 5.07 جنيه تاريخ العملية: 13:34 26-12-21 رقم العملية: 027097061332";

function envelope(event: string, payload: unknown) {
  return { id: "evt-1", webhookId: "wh-1", event, deviceId: "dev-1", payload };
}

function fakeStore(inserted: string[]) {
  const log = { rows: [] as InboundRow[], reports: [] as DeliveryRow[], matched: [] as string[] };
  const store: Store = {
    store: (rows) => {
      log.rows.push(...rows);
      return Promise.resolve(inserted);
    },
    report: (rows) => {
      log.reports.push(...rows);
      return Promise.resolve(rows.length);
    },
    matchMany: (ids) => {
      log.matched.push(...ids);
      return Promise.resolve(ids.map(() => ({ result: "matched" })));
    },
  };
  return { store, log };
}

Deno.test("one sms:received event becomes one row with its parsed fields", () => {
  const rows = toInboundRows(
    envelope("sms:received", {
      messageId: "m1",
      message: MESSAGE,
      sender: "VodafoneCash",
      receivedAt: "2026-12-21T13:34:10.000+02:00",
    }),
  );
  assertEquals(rows.length, 1);
  assertEquals(rows[0].device_id, "dev-1");
  assertEquals(rows[0].message_id, "m1");
  assertEquals(rows[0].parsed_reference, "027097061332");
  assertEquals(rows[0].parsed_amount_piasters, 500);
  assertEquals(rows[0].parse_status, "parsed");
  assertEquals(rows[0].parse_template, "arabic");
});

Deno.test("the SIM and the receiving number are carried through", () => {
  const rows = toInboundRows(
    envelope("sms:received", {
      messageId: "m9",
      message: MESSAGE,
      sender: "VodafoneCash",
      recipient: "00201025846999",
      simNumber: 1,
      receivedAt: "2026-12-21T13:34:10.000+02:00",
    }),
  );
  assertEquals(rows.length, 1);
  assertEquals(rows[0].sim_number, 1);
  assertEquals(rows[0].recipient_wallet, "01025846999");
});

Deno.test("a handset that reports neither SIM nor number still stores the row", () => {
  const rows = toInboundRows(
    envelope("sms:received", {
      messageId: "m10",
      message: MESSAGE,
      sender: "VodafoneCash",
      receivedAt: "2026-12-21T13:34:10.000+02:00",
    }),
  );
  assertEquals(rows.length, 1);
  assertEquals(rows[0].sim_number, null);
  assertEquals(rows[0].recipient_wallet, null);
});

Deno.test("a batch becomes one row per message", () => {
  const rows = toInboundRows(
    envelope("sms:batch:received", {
      messages: [
        { messageId: "m1", message: MESSAGE },
        { messageId: "m2", message: MESSAGE },
      ],
    }),
  );
  assertEquals(rows.map((r) => r.message_id), ["m1", "m2"]);
});

Deno.test("anything that is not an incoming SMS is ignored", () => {
  assertEquals(toInboundRows(envelope("system:ping", {})).length, 0);
  assertEquals(toInboundRows(envelope("sms:delivered", { messageId: "m1" })).length, 0);
  assertEquals(toInboundRows({}).length, 0);
});

Deno.test("a stored message is asked for a decision, and a retry is not", async () => {
  const rows = toInboundRows(envelope("sms:received", { messageId: "m1", message: MESSAGE }));
  const first = fakeStore(["row-1"]);
  const outcome = await accept(rows, [], first.store);
  assertEquals(outcome.stored, 1);
  assertEquals(first.log.matched, ["row-1"]);

  // the same envelope again: the store holds it, so nothing new is decided
  const retry = fakeStore([]);
  const again = await accept(rows, [], retry.store);
  assertEquals(again.stored, 0);
  assertEquals(retry.log.matched, []);
});

Deno.test("a message nobody can read is still stored with what identifies it", () => {
  const rows = toInboundRows(
    envelope("sms:received", {
      messageId: "m9",
      message: "Your Vodafone Cash account was updated. Thank you.",
      sender: "VodafoneCash",
      receivedAt: "2026-12-21T13:34:10.000+02:00",
    }),
  );
  assertEquals(rows.length, 1);
  assertEquals(rows[0].parse_status, "unparsed");
  assertEquals(rows[0].kind, "unknown");
  // the four things a person needs to find the payment by hand
  assertEquals(rows[0].device_id, "dev-1");
  assertEquals(rows[0].message_id, "m9");
  assertEquals(rows[0].sender_id, "VodafoneCash");
  assertEquals(rows[0].received_at, "2026-12-21T13:34:10.000+02:00");
  assertEquals(rows[0].raw_text, "Your Vodafone Cash account was updated. Thank you.");
});

Deno.test("a matching failure is reported, not thrown: the message stays stored", async () => {
  const rows = toInboundRows(envelope("sms:received", { messageId: "m1", message: MESSAGE }));
  const store: Store = {
    store: () => Promise.resolve(["row-1"]),
    report: () => Promise.resolve(0),
    matchMany: () => Promise.reject(new Error("database 500")),
  };
  const outcome = await accept(rows, [], store);
  assertEquals(outcome.stored, 1);
  assertEquals(outcome.decisions[0].result, "error");
});

Deno.test("the phone's delivery reports are stored, not dropped", () => {
  const sent = toDeliveryRows(
    envelope("sms:sent", {
      messageId: "wallet-9d2f0c1e",
      sender: "+201025846123",
      recipient: "+201012345678",
      simNumber: 1,
      partsCount: 1,
      sentAt: "2026-12-21T13:34:10.000+02:00",
    }),
  );
  assertEquals(sent.length, 1);
  assertEquals(sent[0].event, "sms:sent");
  assertEquals(sent[0].message_id, "wallet-9d2f0c1e");
  assertEquals(sent[0].sim_number, 1);
  assertEquals(sent[0].occurred_at, "2026-12-21T13:34:10.000+02:00");

  const delivered = toDeliveryRows(
    envelope("sms:delivered", {
      messageId: "wallet-9d2f0c1e",
      simNumber: 2,
      deliveredAt: "2026-12-21T13:34:12.000+02:00",
    }),
  );
  assertEquals(delivered[0].event, "sms:delivered");
  assertEquals(delivered[0].sim_number, 2);

  const failed = toDeliveryRows(
    envelope("sms:failed", {
      messageId: "wallet-9d2f0c1e",
      reason: "RESULT_ERROR_LIMIT_EXCEEDED",
      failedAt: "2026-12-21T13:34:12.000+02:00",
    }),
  );
  assertEquals(failed[0].event, "sms:failed");
  assertEquals(failed[0].reason, "RESULT_ERROR_LIMIT_EXCEEDED");
});

Deno.test("a report is stored even though it decides nothing, and a ping still stores nothing", async () => {
  const reports = toDeliveryRows(
    envelope("sms:delivered", {
      messageId: "wallet-9d2f0c1e",
      deliveredAt: "2026-12-21T13:34:12Z",
    }),
  );
  const f = fakeStore([]);
  const outcome = await accept([], reports, f.store);
  assertEquals(outcome.reported, 1);
  assertEquals(outcome.stored, 0);
  assertEquals(outcome.decisions, []);
  assertEquals(f.log.reports.length, 1);

  // nothing the phone sends that we do not read becomes a row
  assertEquals(toDeliveryRows(envelope("system:ping", { health: {} })).length, 0);
  assertEquals(toDeliveryRows(envelope("sms:received", { messageId: "m1" })).length, 0);
  assertEquals(toDeliveryRows({}).length, 0);
});
