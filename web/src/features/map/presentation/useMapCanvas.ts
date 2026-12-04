'use client';

import { useEffect, useRef, useState, type RefObject } from 'react';
import type { Map as MapLibreMap, Marker } from 'maplibre-gl';
import { loadMapLibre } from '../data/maplibreLoader';
import { expandClusterAt, showVendors, type VendorColors, type VendorDot } from '../data/vendorLayers';
import {
  DEFAULT_CENTER,
  DEFAULT_ZOOM,
  MAX_ZOOM,
  MIN_ZOOM,
  PIN_ZOOM,
  mapEndpoints,
} from '../domain/mapConfig';
import { buildStyle, type MapLang } from '../domain/mapStyle';
import { boundsOf, isUsablePin, type GeoPoint } from '../domain/geo';
import { LOAD_TIMEOUT_MS, mapStatusFrom, type MapStatus } from '../domain/mapStatus';

export type { MapStatus };

export type MapVendorDot = VendorDot;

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

const FIT_PADDING = 48;
const TILE_SOURCE = 'protomaps';

const cssColor = (name: string): string =>
  getComputedStyle(document.documentElement).getPropertyValue(name).trim();

const vendorColors = (): VendorColors => ({
  dot: cssColor('--color-primary'),
  ring: cssColor('--color-surface'),
  clusterText: cssColor('--color-on-primary'),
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
    let timer: ReturnType<typeof setTimeout> | undefined;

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

        const facts = { idle: false, sourceLoaded: false, sourceFailed: false, timedOut: false };
        const publish = () => {
          if (disposed) return;
          const status = mapStatusFrom(facts);
          setState((prev) => {
            if (prev.status === status) return prev;
            const readyMs = status === 'ready' ? Math.round(performance.now() - startedAt) : null;
            return { status, readyMs };
          });
        };
        timer = setTimeout(() => {
          facts.timedOut = true;
          publish();
        }, LOAD_TIMEOUT_MS);

        map.on('load', () => {
          showVendors(map, latest.current.vendors, vendorColors());
          const box = boundsOf(latest.current.vendors);
          if (box && !isUsablePin(latest.current.pin)) {
            map.fitBounds(box, { padding: FIT_PADDING, maxZoom: PIN_ZOOM, animate: false });
          }
        });
        map.on('idle', () => {
          facts.idle = true;
          facts.sourceLoaded = facts.sourceLoaded || map.isSourceLoaded(TILE_SOURCE);
          publish();
        });
        map.on('dataloading', () => {
          facts.idle = false;
        });
        // our map file failing, or any of its tiles, is the error; a missing font or icon is not
        map.on('error', (event) => {
          if ((event as { sourceId?: string }).sourceId === TILE_SOURCE) {
            facts.sourceFailed = true;
            publish();
          }
        });
        map.on('click', (event) => {
          void expandClusterAt(map, event.point).then((expanded) => {
            const report = latest.current.onPinChange;
            if (!expanded && report) report({ lat: event.lngLat.lat, lon: event.lngLat.lng });
          });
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
      clearTimeout(timer);
      markerRef.current?.remove();
      markerRef.current = null;
      mapRef.current?.remove();
      mapRef.current = null;
    };
  }, [container, lang]);

  useEffect(() => {
    const map = mapRef.current;
    if (map?.isStyleLoaded()) showVendors(map, vendors, vendorColors());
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
