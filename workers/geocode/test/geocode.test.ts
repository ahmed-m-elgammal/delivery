import assert from "node:assert/strict";
import { test } from "node:test";
import { placeFrom, pointFrom } from "../src/index.ts";
import { buildUpstream } from "../src/upstreams.ts";

const at = (q: string) => new URL(`https://geocode.test/?${q}`);

test("a real point passes and the (0,0) a phone reports before a fix does not", () => {
  assert.deepEqual(pointFrom(at("lat=31.1316&lon=33.7984")), { lat: 31.1316, lon: 33.7984 });
  assert.equal(pointFrom(at("lat=0&lon=0")), null);
  assert.equal(pointFrom(at("lat=&lon=")), null);
  assert.equal(pointFrom(at("lat=91&lon=0")), null);
});

test("a missing parameter is not zero", () => {
  // Number(null) and Number("") are both 0, so ?lon= alone used to become the
  // point (0, 33.8) - a real place in the Gulf of Guinea, one upstream call,
  // and a seven-day cached empty answer there. The case above cannot catch
  // that: with both parameters empty the (0,0) rule rejects it, so it passed
  // for a reason it was not written for.
  assert.equal(pointFrom(at("lon=33.7984")), null);
  assert.equal(pointFrom(at("lat=31.1316")), null);
  assert.equal(pointFrom(at("lat=&lon=33.7984")), null);
  assert.equal(pointFrom(at("lat=31.1316&lon=")), null);
});

test("the street is asked for in Arabic, whatever the app asked for", () => {
  // The same point answers the Arabic name to accept-language=ar and the
  // English one to en. The line stored on an address is the one the rider reads
  // at the door, so the answer is pinned to Arabic here and the `lang` the
  // function sends is ignored.
  const ctx = {
    nominatimUrl: "https://nominatim.test/reverse",
    geoapifyUrl: "https://geoapify.test/reverse",
    photonUrl: "https://photon.test/reverse",
    userAgent: "marketak/1 (+https://example.test)",
    geoapifyKey: "k",
  };
  const point = { lat: 31.1316, lon: 33.7984 };

  const nominatim = buildUpstream("nominatim", ctx, point);
  assert.equal(nominatim?.url.searchParams.get("accept-language"), "ar");
  assert.equal(nominatim?.url.searchParams.get("lat"), "31.1316");

  const geoapify = buildUpstream("geoapify", ctx, point);
  assert.equal(geoapify?.url.searchParams.get("lang"), "ar");

  const photon = buildUpstream("photon", ctx, point);
  assert.equal(photon?.url.searchParams.get("lang"), "ar");
});

test("a street answer keeps the city out of the street", () => {
  const place = placeFrom({
    address: { road: "Al Saha", house_number: "12", neighbourhood: "Al Arish", city: "Al Arish" },
  });
  assert.deepEqual(place, { road: "Al Saha", houseNumber: "12", area: "Al Arish", city: "Al Arish" });
});

test("an answer with no road is an empty road, not the city in the street", () => {
  const place = placeFrom({ address: { city: "Al Arish", state: "North Sinai" } });
  assert.equal(place.road, null);
  assert.equal(place.city, "Al Arish");
});
