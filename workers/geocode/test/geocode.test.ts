import assert from "node:assert/strict";
import { test } from "node:test";
import { languageFrom, placeFrom, pointFrom } from "../src/index.ts";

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

test("two languages, anything else is English", () => {
  assert.equal(languageFrom(at("lang=ar")), "ar");
  assert.equal(languageFrom(at("lang=fr")), "en");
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
