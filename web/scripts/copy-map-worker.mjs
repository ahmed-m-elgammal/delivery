// MapLibre runs its tile decoding in a worker file that sits next to its main
// file. The bundler moves the main file, so the worker is copied to public/map
// and the map is told where it is (src/features/map/data/maplibreLoader.ts).
// The copy is generated, so git ignores it.
import { copyFileSync, mkdirSync } from 'node:fs';

mkdirSync('public/map', { recursive: true });
copyFileSync('node_modules/maplibre-gl/dist/maplibre-gl-worker.mjs', 'public/map/maplibre-gl-worker.mjs');
console.log('map worker copied to public/map');
