'use client';

import { useEffect, useRef, useState, type RefObject } from 'react';
import type { GeoJSONSource, Map as MapLibreMap, Marker } from 'maplibre-gl';
import { loadMapLibre } from '../data/maplibreLoader';
import {
  DEFAULT_CENTER,
  DEFAULT_ZOOM,
  MAX_ZOOM,
  MIN_ZOOM,
  PIN_ZOOM,
  VENDOR_SOURCE,
  mapEndpoints,
} from '../domain/mapConfig';
import { buildStyle, type MapLang } from '../domain/mapStyle';
import { boundsOf, isUsablePin, type GeoPoint } from '../domain/geo';

export type MapStatus = 'loading' | 'ready' | 'error';

export interface MapVendorDot extends GeoPoint {
  id: string;
}

interface Options {
  lang: MapLang;
  vendors: readonly MapVendorDot[];
  pin: GeoPoint | null;
  /** Set to make the map pickable: a tap or a drag of the marker reports the new point. */
  onPinChange?: (point: GeoPoint) => void;
}

export interface MapCanvasState {
  status: MapStatus;
  /** Milliseconds from mount to the first fully drawn frame, for the performance check. */
  readyMs: number | null;
}

const DOT_LAYER = 'vendor-dots';
const DOT_RADIUS = 7;
const DOT_STROKE = 2;
const FIT_PADDING = 48;

const cssColor = (name: string): string =>
  getComputedStyle(document.documentElement).getPropertyValue(name).trim();

const toFeatures = (vendors: readonly MapVendorDot[]) => ({
  type: 'FeatureCollection' as const,
  features: vendors
    .filter(isUsablePin)
    .map((v) => ({
      type: 'Feature' as const,
      properties: { id: v.id },
      geometry: { type: 'Point' as const, coordinates: [v.lon, v.lat] },
    })),
});

/**
 * One MapLibre map in the given container. Vendors are one GeoJSON source drawn
 * as dots (no DOM node per vendor, so a few thousand stay smooth); the single
 * pin is one draggable marker. The map is created once per mount and torn down
 * on unmount, which frees its WebGL context.
 */
export function useMapCanvas(container: RefObject<HTMLDivElement | null>, options: Options): MapCanvasState {
  const { lang, vendors, pin, onPinChange } = options;
  const [state, setState] = useState<MapCanvasState>({ status: 'loading', readyMs: null });
  const mapRef = useRef<MapLibreMap | null>(null);
  const markerRef = useRef<Marker | null>(null);
  const latest = useRef({ vendors, pin, onPinChange });
  latest.current = { vendors, pin, onPinChange };

  useEffect(() => {
    const node = container.current;
    if (!node) return undefined;
    const startedAt = performance.now();
    let disposed = false;

    void loadMapLibre()
      .then((maplibre) => {
        if (disposed) return;
        const start = isUsablePin(latest.current.pin) ? latest.current.pin : DEFAULT_CENTER;
        const map = new maplibre.Map({
          container: node,
          style: buildStyle(mapEndpoints(), lang),
          center: [start.lon, start.lat],
          zoom: isUsablePin(latest.current.pin) ? PIN_ZOOM : DEFAULT_ZOOM,
          minZoom: MIN_ZOOM,
          maxZoom: MAX_ZOOM,
          attributionControl: { compact: true },
        });
        mapRef.current = map;
        map.addControl(new maplibre.NavigationControl({ showCompass: false }), 'top-right');

        map.on('load', () => {
          map.addSource(VENDOR_SOURCE, { type: 'geojson', data: toFeatures(latest.current.vendors) });
          map.addLayer({
            id: DOT_LAYER,
            type: 'circle',
            source: VENDOR_SOURCE,
            paint: {
              'circle-radius': DOT_RADIUS,
              'circle-color': cssColor('--color-primary'),
              'circle-stroke-color': cssColor('--color-surface'),
              'circle-stroke-width': DOT_STROKE,
            },
          });
          const box = boundsOf(latest.current.vendors);
          if (box && !isUsablePin(latest.current.pin)) {
            map.fitBounds(box, { padding: FIT_PADDING, maxZoom: PIN_ZOOM, animate: false });
          }
        });

        map.once('idle', () => {
          if (!disposed) setState({ status: 'ready', readyMs: Math.round(performance.now() - startedAt) });
        });
        map.on('error', (event) => {
          // a missing tile or glyph is noise; a source that never loads is not
          if (event.error && /pmtiles|source|Failed to fetch/i.test(String(event.error.message))) {
            if (!disposed) setState((s) => (s.status === 'ready' ? s : { status: 'error', readyMs: null }));
          }
        });
        map.on('click', (event) => {
          const report = latest.current.onPinChange;
          if (report) report({ lat: event.lngLat.lat, lon: event.lngLat.lng });
        });

        const markerTarget = latest.current.onPinChange ? new maplibre.Marker({
          color: cssColor('--color-primary'),
          draggable: true,
        }) : new maplibre.Marker({ color: cssColor('--color-primary') });
        markerRef.current = markerTarget;
        if (isUsablePin(latest.current.pin)) {
          markerTarget.setLngLat([latest.current.pin.lon, latest.current.pin.lat]).addTo(map);
        }
        markerTarget.on('dragend', () => {
          const at = markerTarget.getLngLat();
          latest.current.onPinChange?.({ lat: at.lat, lon: at.lng });
        });
      })
      .catch(() => {
        if (!disposed) setState({ status: 'error', readyMs: null });
      });

    return () => {
      disposed = true;
      markerRef.current?.remove();
      markerRef.current = null;
      mapRef.current?.remove();
      mapRef.current = null;
    };
  }, [container, lang]);

  useEffect(() => {
    const map = mapRef.current;
    const source = map?.getSource(VENDOR_SOURCE) as GeoJSONSource | undefined;
    source?.setData(toFeatures(vendors));
  }, [vendors, state.status]);

  useEffect(() => {
    const map = mapRef.current;
    const marker = markerRef.current;
    if (!map || !marker) return;
    if (isUsablePin(pin)) {
      marker.setLngLat([pin.lon, pin.lat]).addTo(map);
      const centre = map.getCenter();
      const far = Math.abs(centre.lat - pin.lat) > 0.0005 || Math.abs(centre.lng - pin.lon) > 0.0005;
      if (far) map.easeTo({ center: [pin.lon, pin.lat], zoom: Math.max(map.getZoom(), PIN_ZOOM) });
    } else {
      marker.remove();
    }
  }, [pin, state.status]);

  return state;
}
