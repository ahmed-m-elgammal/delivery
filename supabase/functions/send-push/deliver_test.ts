import { assertEquals } from "@std/assert";
import { deliver } from "./deliver.ts";
import {
  bodyKey,
  buildMessage,
  isDeadToken,
  notificationIdFrom,
  type PendingNotification,
} from "./payload.ts";
import type { Store } from "./store.ts";

const note: PendingNotification = {
  id: "8f300000-0000-4000-8000-000000000020",
  user_id: "8f300000-0000-4000-8000-000000000001",
  order_id: "8f300000-0000-4000-8000-000000000030",
  part_id: "8f300000-0000-4000-8000-000000000040",
  status_code: "on_the_way",
  text_key: "status.on_the_way",
  type: "order_status",
  delivery_state: "pending",
};

function fakeStore(n: PendingNotification | null, tokens: string[]) {
  const log = { dropped: [] as string[], finished: [] as string[] };
  const store: Store = {
    notification: () => Promise.resolve(n),
    tokens: () => Promise.resolve(tokens),
    dropToken: (t) => {
      log.dropped.push(t);
      return Promise.resolve();
    },
    finish: (_id, s) => {
      log.finished.push(s);
      return Promise.resolve();
    },
  };
  return { store, log };
}

Deno.test("the push carries keys and data, never words", () => {
  const m = buildMessage("tok", note).message;
  assertEquals(m.android.notification.body_loc_key, "push_status_on_the_way");
  assertEquals(m.android.notification.title_loc_key, "push_title_order");
  assertEquals(m.android.notification.channel_id, "order_updates");
  assertEquals(m.apns.payload.aps.alert["loc-key"], "push_status_on_the_way");
  assertEquals(m.data.order_id, note.order_id);
  // the bag, so a rider's tap can open the right card when an order is two
  assertEquals(m.data.part_id, note.part_id);
  assertEquals(m.data.status_code, "on_the_way");
  assertEquals(JSON.stringify(m).includes("Your order"), false);
});

Deno.test("a status key becomes a native string name", () => {
  assertEquals(bodyKey("status.ready_for_pickup"), "push_status_ready_for_pickup");
  assertEquals(bodyKey("status.Bad Key!"), "push_status_updated");
  assertEquals(bodyKey(null), "push_status_updated");
});

Deno.test("only a real notification id is accepted", () => {
  assertEquals(notificationIdFrom({ notification_id: note.id }), note.id);
  assertEquals(notificationIdFrom({ notification_id: "x; drop table" }), null);
  assertEquals(notificationIdFrom(null), null);
  assertEquals(notificationIdFrom({}), null);
});

Deno.test("a dead token is told apart from a transient failure", () => {
  assertEquals(isDeadToken(404, null), true);
  assertEquals(
    isDeadToken(400, { error: { details: [{ errorCode: "UNREGISTERED" }] } }),
    true,
  );
  assertEquals(isDeadToken(503, null), false);
});

Deno.test("every device gets the push and the row is marked sent", async () => {
  const { store, log } = fakeStore(note, ["a", "b"]);
  const out = await deliver(
    note.id,
    store,
    () => Promise.resolve({ ok: true, status: 200, body: {} }),
  );
  assertEquals(out, { result: "sent", sent: 2, dropped: 0 });
  assertEquals(log.finished, ["sent"]);
});

Deno.test("a dead token is removed and the live one still counts", async () => {
  const { store, log } = fakeStore(note, ["dead", "live"]);
  const out = await deliver(note.id, store, (m) => {
    const token = (m as { message: { token: string } }).message.token;
    return Promise.resolve(
      token === "dead"
        ? { ok: false, status: 404, body: null }
        : { ok: true, status: 200, body: {} },
    );
  });
  assertEquals(out, { result: "sent", sent: 1, dropped: 1 });
  assertEquals(log.dropped, ["dead"]);
});

Deno.test("no device, or every send failing, marks the row failed", async () => {
  const none = fakeStore(note, []);
  assertEquals(
    (await deliver(note.id, none.store, () => Promise.reject())).result,
    "failed",
  );
  const down = fakeStore(note, ["a"]);
  const out = await deliver(
    note.id,
    down.store,
    () => Promise.resolve({ ok: false, status: 503, body: null }),
  );
  assertEquals(out.result, "failed");
  assertEquals(down.log.dropped, []);
});

Deno.test("an already sent or missing notification is not pushed again", async () => {
  const sent = fakeStore({ ...note, delivery_state: "sent" }, ["a"]);
  assertEquals((await deliver(note.id, sent.store, () => Promise.reject())).result, "skipped");
  const gone = fakeStore(null, ["a"]);
  assertEquals((await deliver(note.id, gone.store, () => Promise.reject())).result, "skipped");
});
