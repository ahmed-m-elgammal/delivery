// What a pasted link carries, tested against the links Ali actually sent.
//
// The four resolved addresses below are what his four short links 302 to,
// captured by following them. Two of them carry a plus code, two carry nothing
// but a name and an id, and the difference is the whole point: a place page
// with no pin must be refused, not turned into a guess.
import assert from 'node:assert/strict';
import { test } from 'node:test';
import { pointFromMapsUrl } from '../src/link.ts';
import { decodePlusCode, encodePoint, distanceKm } from '../src/plusCode.ts';

const ARISH = { lat: 31.13, lon: 33.8 };

const ROKNA =
  'https://www.google.com/maps/place/Rokna+Restaurant+and+Cafe/data=!4m2!3m1!1s0x14fc2b00297003a7:0x44ba3bde6c9f96cb!18m1!1e1';
const CREPE =
  'https://www.google.com/maps/place/Crepe+Corner,+Qesm+Thaleth+Al+Arish,+North+Sinai+Governorate+8953632/data=!4m2!3m1!1s0x14fc2bdb520be987:0x8764e1df051989ac!18m1!1e1';
const PIZZA =
  'https://www.google.com/maps/place/4PC9%2BH84+Pizza+Roma+%7C+%D8%A7%D9%84%D8%B9%D8%B1%D9%8A%D8%B4%D8%8C+Third+Al+Areesh/data=!4m2!3m1!1s0x14fc2b17d398bead:0xbc794';
const TEBY =
  'https://www.google.com/maps/place/4PCC%2BRC6+%D9%85%D8%B7%D8%B9%D9%85+%D8%AA%D8%B1%D9%88%D9%8A%D9%82%D8%A9,+Shokry+Al+Kotaly+St,+Third+Al+Areesh/data=!4m2!3m1!1s0x14fc2b007a746dcb:0x398d8fff2cb8817';

test('a place link with only a name and an id carries no pin', () => {
  assert.equal(pointFromMapsUrl(ROKNA, ARISH), 'no_pin');
  assert.equal(pointFromMapsUrl(CREPE, ARISH), 'no_pin');
});

test('a plus code in the link is decoded, and lands where the shop is', () => {
  const pizza = pointFromMapsUrl(PIZZA, ARISH);
  assert.equal(typeof pizza, 'object');
  if (typeof pizza !== 'object') return;
  assert.equal(pizza.source, 'plus_code');
  // the pin we already hold for Pizza Corner is 31.1213791, 33.7183281
  assert.ok(distanceKm(pizza.point, { lat: 31.1213791, lon: 33.7183281 }) * 1000 < 15);
  // and it is marked approximate, so the screen cannot present it as exact
  assert.equal(pizza.approximate, true);

  const teby = pointFromMapsUrl(TEBY, ARISH);
  assert.equal(typeof teby, 'object');
  if (typeof teby !== 'object') return;
  // this one is a cell, not the door: it sits about 77 m from the pin we hold
  const off = distanceKm(teby.point, { lat: 31.1214033, lon: 33.7214086 }) * 1000;
  assert.ok(off > 50 && off < 120, `expected the known cell offset, got ${Math.round(off)} m`);
});

test('a short plus code with nothing to pair it with is refused, not guessed', () => {
  // without a reference the code names no town at all, so there is no point to
  // fill and the screen must fall back to the numbers
  assert.equal(pointFromMapsUrl(PIZZA, null), 'needs_reference');
  // with a reference it lands beside that reference, which is exactly why the
  // dashboard sends the map it is showing and why the result is marked
  // approximate: a code paired with the wrong town is a pin in the wrong town
  const london = pointFromMapsUrl(PIZZA, { lat: 51.5, lon: -0.12 });
  assert.equal(typeof london, 'object');
  if (typeof london === 'object') {
    assert.ok(london.point.lat > 51 && london.point.lat < 52);
    assert.equal(london.approximate, true);
  }
});

test('a link centred on a point carries that point', () => {
  const at = pointFromMapsUrl('https://www.google.com/maps/@31.1219107,33.7188376,17z', null);
  assert.equal(typeof at, 'object');
  if (typeof at !== 'object') return;
  assert.deepEqual(at.point, { lat: 31.1219107, lon: 33.7188376 });
  assert.equal(at.source, 'coordinates');
});

test('a data= pin and a directions destination carry a point', () => {
  const pin = pointFromMapsUrl('https://www.google.com/maps/place/x/data=!4m2!3m1!8m2!3d31.1214033!4d33.7214086', null);
  assert.equal(typeof pin, 'object');
  if (typeof pin === 'object') assert.deepEqual(pin.point, { lat: 31.1214033, lon: 33.7214086 });

  const dest = pointFromMapsUrl('https://www.google.com/maps/dir/?api=1&destination=31.1219,33.7188', null);
  assert.equal(typeof dest, 'object');
  if (typeof dest === 'object') assert.deepEqual(dest.point, { lat: 31.1219, lon: 33.7188 });
});

test('a search or a list carries no pin', () => {
  assert.equal(pointFromMapsUrl('https://www.google.com/maps/search/pizza+arish', null), 'no_pin');
  assert.equal(pointFromMapsUrl('https://www.google.com/maps/place/Rokna+Restaurant+and+Cafe/@45.83,-119.69,4z', null), 'no_pin');
});

test('a plus code decodes to the same place the spec example names', () => {
  // the example from Google's own open location code documentation
  const zurich = decodePlusCode('8FVC9G8F+6W', null);
  assert.ok(zurich);
  assert.ok(Math.abs(zurich.point.lat - 47.3655) < 0.001);
  assert.ok(Math.abs(zurich.point.lon - 8.52475) < 0.001);
});

test('a point encodes to a code that decodes back to it', () => {
  const code = encodePoint({ lat: 31.1219107, lon: 33.7188376 }, 11);
  const back = decodePlusCode(`${code.slice(0, 8)}+${code.slice(8)}`, null);
  assert.ok(back);
  assert.ok(distanceKm(back.point, { lat: 31.1219107, lon: 33.7188376 }) < 0.02);
});
