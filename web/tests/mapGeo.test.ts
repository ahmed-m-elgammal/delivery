import assert from 'node:assert/strict';
import { test } from 'node:test';
import { boundsOf, haversineKm, isUsablePin, sortNearest } from '../src/features/map/domain/geo.ts';
import { distanceLabel } from '../src/features/map/domain/distanceLabel.ts';
import { demoVendors, previewCount } from '../src/features/map/domain/demoVendors.ts';
import { mapEndpoints } from '../src/features/map/domain/mapConfig.ts';

const arish = { lat: 31.1316, lon: 33.7984 };

test('haversine: zero for the same point, about 111 km per degree of latitude', () => {
  assert.equal(haversineKm(arish, arish), 0);
  const degree = haversineKm({ lat: 31, lon: 33 }, { lat: 32, lon: 33 });
  assert.ok(Math.abs(degree - 111.2) < 0.3, String(degree));
});

test('a pin the server would refuse is not usable', () => {
  assert.equal(isUsablePin({ lat: 0, lon: 0 }), false);
  assert.equal(isUsablePin({ lat: 91, lon: 10 }), false);
  assert.equal(isUsablePin({ lat: 10, lon: -181 }), false);
  assert.equal(isUsablePin({ lat: Number.NaN, lon: 10 }), false);
  assert.equal(isUsablePin(null), false);
  assert.equal(isUsablePin(arish), true);
});

test('nearest first, no pin last, ties keep their order', () => {
  const items = [
    { id: 'far', lat: 31.3, lon: 33.8 },
    { id: 'none', lat: Number.NaN, lon: Number.NaN },
    { id: 'near', lat: 31.14, lon: 33.8 },
    { id: 'tie-a', lat: 31.2, lon: 33.8 },
    { id: 'tie-b', lat: 31.2, lon: 33.8 },
  ];
  const rows = sortNearest(items, arish, (item) => item);
  assert.deepEqual(rows.map((r) => r.item.id), ['near', 'tie-a', 'tie-b', 'far', 'none']);
  assert.equal(rows[4].distanceKm, null);
});

test('with no origin nothing is reordered and nothing has a distance', () => {
  const items = [{ lat: 31.3, lon: 33.8 }, { lat: 31.14, lon: 33.8 }];
  const rows = sortNearest(items, null, (item) => item);
  assert.deepEqual(rows.map((r) => r.item), items);
  assert.ok(rows.every((r) => r.distanceKm === null));
});

test('bounds ignore unusable points', () => {
  assert.equal(boundsOf([]), null);
  assert.deepEqual(boundsOf([{ lat: 1, lon: 2 }, { lat: 3, lon: 4 }, { lat: 0, lon: 0 }]), [2, 1, 4, 3]);
});

test('distance label: tens of metres under a kilometre, one decimal above, Western digits', () => {
  assert.deepEqual(distanceLabel(0.234, 'ar'), { key: 'map.distance.m', value: '230' });
  assert.deepEqual(distanceLabel(0.001, 'en'), { key: 'map.distance.m', value: '10' });
  assert.deepEqual(distanceLabel(2.349, 'ar'), { key: 'map.distance.km', value: '2.3' });
  assert.equal(distanceLabel(12, 'ar').value.match(/[\u0660-\u0669]/), null);
});

test('demo vendors are repeatable and a few have no pin', () => {
  assert.deepEqual(demoVendors(60), demoVendors(60));
  assert.equal(demoVendors(60).filter((v) => !isUsablePin(v)).length, 2);
});

test('sorting five thousand vendors is fast', () => {
  const vendors = demoVendors(5000);
  const started = performance.now();
  const rows = sortNearest(vendors, arish, (v) => v);
  assert.equal(rows.length, 5000);
  assert.ok(performance.now() - started < 200);
});

test('preview count is bounded', () => {
  assert.equal(previewCount(''), 40);
  assert.equal(previewCount('?n=abc'), 40);
  assert.equal(previewCount('?n=-3'), 40);
  assert.equal(previewCount('?n=10000'), 10000);
  assert.equal(previewCount('?n=999999'), 20000);
});

test('endpoints: env wins, trailing slash trimmed, defaults for development', () => {
  assert.deepEqual(mapEndpoints({}), {
    tilesUrl: '/map/region.pmtiles',
    assetsUrl: 'https://protomaps.github.io/basemaps-assets',
  });
  assert.equal(mapEndpoints({ NEXT_PUBLIC_MAP_TILES_URL: 'https://t.example/e.pmtiles', NEXT_PUBLIC_MAP_ASSETS_URL: 'https://a.example/' }).assetsUrl, 'https://a.example');
});
