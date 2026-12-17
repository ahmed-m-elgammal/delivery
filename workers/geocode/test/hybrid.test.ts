import assert from "node:assert/strict";
import { test } from "node:test";
import { gridOf, isEmpty, placeFromGeoapify, placeFromPhoton } from "../src/place.ts";
import { classify, coolOffMs, parseCaps } from "../src/upstreams.ts";
import { markDown, newLedger, reserve, roll } from "../src/budget.ts";

const caps = {
  nominatim: { daily: 2, monthly: 10, rps: 1 },
  geoapify: { daily: 2, monthly: 10, rps: 5 },
  photon: { daily: 2, monthly: 10, rps: 1 },
};
const all = { nominatim: true, geoapify: true, photon: true };
const T0 = Date.parse("2026-12-17T10:00:00Z");

test("a point with nothing near it is an answer, not a fault", () => {
  // Nominatim answers 404 Unable to geocode for a point in the desert. The
  // single-provider worker turned that into a 502.
  assert.equal(classify("nominatim", 404, null).kind, "empty");
});

test("404 is nothing here only for the provider that means it", () => {
  // Nominatim answers 404 for a point with nothing near it. Geoapify and
  // Photon do not: a 404 from them is a wrong path or a dead host. Treating it
  // as an empty answer cached nothing for a week, never charged the budget,
  // never cooled them off, and let /health call them healthy.
  assert.equal(classify("geoapify", 404, null).kind, "error");
  assert.equal(classify("photon", 404, null).kind, "error");
});

test("a refusal is a refusal, not an empty answer", () => {
  assert.equal(classify("nominatim", 403, null).kind, "blocked");
  assert.equal(classify("geoapify", 401, null).kind, "blocked");
  assert.equal(classify("geoapify", 429, null).kind, "limited");
  assert.equal(classify("photon", 500, null).kind, "error");
  assert.equal(classify("photon", "network down", null).kind, "error");
});

test("each provider is reduced to the same four fields", () => {
  const geo = classify("geoapify", 200, {
    features: [{ properties: { street: "Al Saha Street", housenumber: "12", suburb: "Al Arish", city: "El Arish" } }],
  });
  assert.equal(geo.kind, "ok");
  assert.deepEqual(geo.kind === "ok" ? geo.place : null, {
    road: "Al Saha Street",
    houseNumber: "12",
    area: "Al Arish",
    city: "El Arish",
  });

  const photon = classify("photon", 200, { features: [{ properties: { street: "شارع الساحه", city: "Arish" } }] });
  assert.equal(photon.kind, "ok");

  assert.equal(classify("photon", 200, { features: [] }).kind, "empty");
  assert.equal(classify("geoapify", 200, { features: [] }).kind, "empty");
});

test("photon never puts the city in the street line", () => {
  const place = placeFromPhoton({ features: [{ properties: { name: "El Arish", osm_key: "place", city: "El Arish" } }] });
  assert.equal(place.road, null);
  assert.equal(place.city, "El Arish");
  assert.equal(placeFromGeoapify({ features: [] }).road, null);
  assert.equal(isEmpty(placeFromGeoapify({ features: [] })), true);
});

test("two points on one street share a cache key, two streets apart do not", () => {
  const a = gridOf({ lat: 31.13161, lon: 33.79841 });
  const b = gridOf({ lat: 31.13162, lon: 33.79842 });
  const c = gridOf({ lat: 31.14000, lon: 33.79842 });
  assert.equal(a, b);
  assert.notEqual(a, c);
});

test("the first upstream is charged, and the second is asked when it is spent", () => {
  let ledger = newLedger(T0);
  const first = reserve(ledger, caps, all, T0);
  assert.equal(first.decision.allowed, true);
  assert.equal(first.decision.allowed === true ? first.decision.upstream : "", "nominatim");

  // one second later nominatim's 1 rps gap has passed, but its day is spent
  const later = T0 + 1000;
  const second = reserve(first.ledger, caps, all, later);
  assert.equal(second.decision.allowed === true ? second.decision.upstream : "", "nominatim");
  const third = reserve(second.ledger, caps, all, later + 1000);
  assert.equal(third.decision.allowed === true ? third.decision.upstream : "", "geoapify");
  ledger = third.ledger;
  assert.equal(ledger.spent.nominatim.d, 2);
  assert.equal(ledger.spent.geoapify.d, 1);
});

test("a provider asked a moment ago is not asked again inside its rate gap", () => {
  const first = reserve(newLedger(T0), caps, all, T0);
  const immediately = reserve(first.ledger, caps, all, T0 + 200);
  assert.equal(immediately.decision.allowed === true ? immediately.decision.upstream : "", "geoapify");
});

test("when every budget is spent the answer is no, not an extra call", () => {
  let ledger = newLedger(T0);
  for (let i = 0; i < 20; i++) {
    const step = reserve(ledger, caps, all, T0 + i * 1000);
    if (step.decision.allowed) ledger = step.ledger;
    else {
      assert.equal(step.decision.reason, "budget_spent");
      return;
    }
  }
  assert.fail("the budget never refused");
});

test("an upstream that is cooling off is skipped, not counted", () => {
  const ledger = markDown(newLedger(T0), "nominatim", "blocked", T0);
  assert.equal(coolOffMs("blocked"), 6 * 60 * 60 * 1000);
  const decision = reserve(ledger, caps, all, T0 + 1000);
  assert.equal(decision.decision.allowed === true ? decision.decision.upstream : "", "geoapify");
  // a week later it is tried again
  const later = reserve(ledger, caps, all, T0 + 7 * 24 * 60 * 60 * 1000);
  assert.equal(later.decision.allowed === true ? later.decision.upstream : "", "nominatim");
});

test("a new day resets the day, a new month resets both", () => {
  let ledger = newLedger(T0);
  const first = reserve(ledger, caps, all, T0);
  ledger = first.ledger;

  const tomorrow = roll(ledger, T0 + 24 * 60 * 60 * 1000);
  assert.equal(tomorrow.spent.nominatim.d, 0);
  assert.equal(tomorrow.spent.nominatim.m, 1);

  const nextMonth = roll(tomorrow, Date.parse("2027-01-01T00:00:01Z"));
  assert.equal(nextMonth.spent.nominatim.d, 0);
  assert.equal(nextMonth.spent.nominatim.m, 0);
});

test("an upstream we hold no key for is never picked", () => {
  const configured = { nominatim: false, geoapify: true, photon: false };
  const decision = reserve(newLedger(T0), caps, configured, T0);
  assert.equal(decision.decision.allowed === true ? decision.decision.upstream : "", "geoapify");

  const none = reserve(newLedger(T0), caps, { nominatim: false, geoapify: false, photon: false }, T0);
  assert.equal(none.decision.allowed, false);
  assert.equal(none.decision.allowed === false ? none.decision.reason : "", "no_upstream_configured");
});

test("caps fall back to ours when the var is missing or broken", () => {
  assert.equal(parseCaps(undefined).nominatim.daily, 2000);
  assert.equal(parseCaps("{not json").geoapify.daily, 2400);
  assert.equal(parseCaps('{"geoapify":{"daily":10,"monthly":100,"rps":2}}').geoapify.daily, 10);
});
