import { assertEquals } from "@std/assert";
import { deliver, deliverDispatch } from "./deliver.ts";
import {
  bodyKey,
  buildMessage,
  buildPoolMessage,
  type Dispatch,
  isDeadToken,
  notificationIdFrom,
  type PendingAnnouncement,
  type PendingNotification,
} from "./payload.ts";
import type { DispatchResult, Store } from "./store.ts";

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
    dispatch: () => Promise.resolve(null),
    announcement: () => Promise.resolve(null),
    startDispatch: () => Promise.resolve(false),
    finishDispatch: () => Promise.resolve(),
    poolTargets: () => Promise.resolve([]),
    announcementTargets: () => Promise.resolve([]),
  };
  return { store, log };
}

const poolDispatch: Dispatch = {
  id: "8f300000-0000-4000-8000-000000000050",
  kind: "pool",
  type: "rider_pool",
  order_id: note.order_id,
  part_id: note.part_id,
  announcement_id: null,
  state: "pending",
  started_at: null,
};

const announcement: PendingAnnouncement = {
  id: "8f300000-0000-4000-8000-000000000060",
  title_ar: "إغلاق الليلة",
  title_en: "Closed tonight",
  body_ar: "نغلق الساعة العاشرة",
  body_en: "We close at ten",
  image_url: null,
  canceled_at: null,
};

function fakeDispatchStore(opts: {
  dispatch?: Dispatch | null;
  announcement?: PendingAnnouncement | null;
  targets?: { token: string; locale: string }[];
  claimed?: boolean;
}) {
  const log = {
    dropped: [] as string[],
    finished: [] as DispatchResult[],
  };
  const store: Store = {
    notification: () => Promise.resolve(null),
    tokens: () => Promise.resolve([]),
    dropToken: (t) => {
      log.dropped.push(t);
      return Promise.resolve();
    },
    finish: () => Promise.resolve(),
    dispatch: () => Promise.resolve(opts.dispatch ?? null),
    announcement: () => Promise.resolve(opts.announcement ?? null),
    startDispatch: () => Promise.resolve(opts.claimed ?? true),
    finishDispatch: (_id, r) => {
      log.finished.push(r);
      return Promise.resolve();
    },
    poolTargets: () => Promise.resolve(opts.targets ?? []),
    announcementTargets: () => Promise.resolve(opts.targets ?? []),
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

Deno.test("the pool push names the order and sends keys only", () => {
  const m = buildPoolMessage("tok", note.order_id!, note.part_id).message;
  assertEquals(m.data.type, "rider_pool");
  assertEquals(m.data.order_id, note.order_id);
  assertEquals(m.data.part_id, note.part_id);
  assertEquals(m.android.notification.title_loc_key, "push_title_new_order");
  assertEquals(m.android.notification.channel_id, "order_updates");
  assertEquals(JSON.stringify(m).includes("order"), true);
});

Deno.test("one invocation reaches every free rider", async () => {
  const { store, log } = fakeDispatchStore({
    dispatch: poolDispatch,
    targets: [
      { token: "r1", locale: "ar" },
      { token: "r2", locale: "en" },
      { token: "r3", locale: "ar" },
    ],
  });
  const seen: string[] = [];
  const out = await deliverDispatch(poolDispatch.id, store, (m) => {
    seen.push((m as { message: { token: string } }).message.token);
    return Promise.resolve({ ok: true, status: 200, body: {} });
  });
  assertEquals(out, { result: "sent", sent: 3, dropped: 0 });
  assertEquals(seen, ["r1", "r2", "r3"]);
  assertEquals(log.finished[0].state, "sent");
  assertEquals(log.finished[0].targets, 3);
});

Deno.test("a pool with nobody free is recorded as skipped, not failed", async () => {
  const { store, log } = fakeDispatchStore({ dispatch: poolDispatch, targets: [] });
  const out = await deliverDispatch(poolDispatch.id, store, () => Promise.reject());
  assertEquals(out.result, "skipped");
  assertEquals(log.finished[0].state, "skipped");
  assertEquals(log.finished[0].note, "nobody_free");
});

Deno.test("a dispatch another call already claimed is not sent again", async () => {
  const { store, log } = fakeDispatchStore({
    dispatch: poolDispatch,
    targets: [{ token: "r1", locale: "ar" }],
    claimed: false,
  });
  const out = await deliverDispatch(poolDispatch.id, store, () => Promise.reject());
  assertEquals(out.result, "skipped");
  assertEquals(log.finished.length, 0);
});

Deno.test("each phone gets the announcement in the language it reads", async () => {
  const { store } = fakeDispatchStore({
    dispatch: {
      ...poolDispatch,
      kind: "announcement",
      type: "announcement",
      order_id: null,
      announcement_id: announcement.id,
    },
    announcement,
    targets: [{ token: "ar-phone", locale: "ar" }, { token: "en-phone", locale: "en" }],
  });
  const titles: string[] = [];
  await deliverDispatch(poolDispatch.id, store, (m) => {
    const msg = (m as { message: { android: { notification: { title: string } } } }).message;
    titles.push(msg.android.notification.title);
    return Promise.resolve({ ok: true, status: 200, body: {} });
  });
  assertEquals(titles, [announcement.title_ar, announcement.title_en]);
});

Deno.test("a canceled announcement is not sent", async () => {
  const { store, log } = fakeDispatchStore({
    dispatch: {
      ...poolDispatch,
      kind: "announcement",
      type: "announcement",
      order_id: null,
      announcement_id: announcement.id,
    },
    announcement: { ...announcement, canceled_at: new Date().toISOString() },
    targets: [{ token: "a", locale: "ar" }],
  });
  const out = await deliverDispatch(poolDispatch.id, store, () => Promise.reject());
  assertEquals(out.result, "skipped");
  assertEquals(log.finished[0].note, "canceled");
});
