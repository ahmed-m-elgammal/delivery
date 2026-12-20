'use client';

// The pin, and the two numbers beside it, as one piece of state.
//
// The map and the fields are two ways into the same point, so they cannot each
// keep their own copy: a tap or a drag writes both fields, and a pair typed into
// a field moves the pin. `pin` is the point the map draws and the last one the
// text made; `draft` is what the text makes right now, which is what a save
// would store. They differ only while the text is not a point yet, and then
// `draft` is null and the screen's save stays shut.
import { useCallback, useMemo, useState } from 'react';
import { useI18n } from '@/i18n';
import { formatDecimal } from '@/lib/format';
import { resolveMapsLink } from '../data/mapsLink';
import { isUsablePin, type GeoPoint } from '../domain/geo';
import { DEFAULT_CENTER } from '../domain/mapConfig';
import type { LinkRefusal } from '../domain/mapsLink';
import {
  coordinateFailure,
  pointFromCoordinateText,
  splitCoordinatePair,
  type CoordinateFailure,
} from '../domain/pinInput';

export type LocateFailure = 'denied' | 'unavailable';

export interface PinPickerState {
  pin: GeoPoint | null;
  locating: boolean;
  failure: LocateFailure | null;
  /** The map reports a tap or a drag; unusable points (NaN, 0/0) are ignored. */
  setPin: (point: GeoPoint) => void;
  clear: () => void;
  useMyLocation: () => void;
  /** Latitude and longitude as typed. They follow the pin and are a way into it. */
  latText: string;
  lonText: string;
  setLatText: (text: string) => void;
  setLonText: (text: string) => void;
  /** Whether the admin has typed in a field yet, so an empty one is not red on arrival. */
  latTouched: boolean;
  lonTouched: boolean;
  latFailure: CoordinateFailure | null;
  lonFailure: CoordinateFailure | null;
  /** Both halves are numbers in range but together they are not a place, e.g. 0, 0. */
  pairFailure: CoordinateFailure | null;
  /** What a save would store: null while the two fields do not make a usable point. */
  draft: GeoPoint | null;
  /** The pasted Google Maps link, and what the reader made of it. */
  linkText: string;
  setLinkText: (text: string) => void;
  linkBusy: boolean;
  linkFailure: LinkRefusal | null;
  /** True while the pin came from a decoded plus code: the block, not the door. */
  linkApproximate: boolean;
  /** True when the link gave exact coordinates, so the two numbers can stay hidden. */
  exactFromLink: boolean;
  resolveLink: () => void;
}

type Locator = (
  onFix: (point: GeoPoint) => void,
  onFail: (failure: LocateFailure) => void,
) => void;

const GEOLOCATION_TIMEOUT_MS = 10000;
const PERMISSION_DENIED = 1;

/** The browser's one-shot position, mapped onto the two failures the screen words. */
const browserLocator: Locator = (onFix, onFail) => {
  if (typeof navigator === 'undefined' || !navigator.geolocation) {
    onFail('unavailable');
    return;
  }
  navigator.geolocation.getCurrentPosition(
    (position) => onFix({ lat: position.coords.latitude, lon: position.coords.longitude }),
    (error) => onFail(error.code === PERMISSION_DENIED ? 'denied' : 'unavailable'),
    { enableHighAccuracy: true, timeout: GEOLOCATION_TIMEOUT_MS },
  );
};

/** State of the pin picker. The locator is injectable so tests need no browser. */
export function usePinPicker(initial: GeoPoint | null = null, locate: Locator = browserLocator): PinPickerState {
  const { locale } = useI18n();
  const start = isUsablePin(initial) ? initial : null;
  const [pin, setPinState] = useState<GeoPoint | null>(start);
  const [latText, setLatText] = useState(() => (start ? formatDecimal(start.lat, locale) : ''));
  const [lonText, setLonText] = useState(() => (start ? formatDecimal(start.lon, locale) : ''));
  const [latTouched, setLatTouched] = useState(false);
  const [lonTouched, setLonTouched] = useState(false);
  const [locating, setLocating] = useState(false);
  const [failure, setFailure] = useState<LocateFailure | null>(null);
  const [linkText, setLinkTextState] = useState('');
  const [linkBusy, setLinkBusy] = useState(false);
  const [linkFailure, setLinkFailure] = useState<LinkRefusal | null>(null);
  const [linkApproximate, setLinkApproximate] = useState(false);
  const [exactFromLink, setExactFromLink] = useState(false);

  /** A point from outside the fields - a tap, a drag, the phone's position: both fields follow it. */
  const setPin = useCallback(
    (point: GeoPoint) => {
      if (!isUsablePin(point)) return;
      setFailure(null);
      setPinState(point);
      setLatText(formatDecimal(point.lat, locale));
      setLonText(formatDecimal(point.lon, locale));
      setExactFromLink(false);
      setLinkApproximate(false);
    },
    [locale],
  );

  /** Typed text: the pin moves only once both halves make a usable point. */
  const typeInto = useCallback((axis: 'lat' | 'lon', text: string) => {
    const pair = splitCoordinatePair(text);
    // a pasted pair fills both fields wherever it was pasted, and a single
    // number only the field it was typed in
    const nextLat = pair ? pair.lat : axis === 'lat' ? text : latText;
    const nextLon = pair ? pair.lon : axis === 'lon' ? text : lonText;
    if (axis === 'lat') setLatTouched(true);
    else setLonTouched(true);
    setLatText(nextLat);
    setLonText(nextLon);
    const point = pointFromCoordinateText(nextLat, nextLon);
    if (point) {
      setFailure(null);
      setPinState(point);
    }
  }, [latText, lonText]);

  const setLatTextValue = useCallback((text: string) => typeInto('lat', text), [typeInto]);
  const setLonTextValue = useCallback((text: string) => typeInto('lon', text), [typeInto]);

  const clear = useCallback(() => {
    setFailure(null);
    setPinState(null);
    setLatText('');
    setLonText('');
    setLatTouched(false);
    setLonTouched(false);
  }, []);

  const useMyLocation = useCallback(() => {
    setLocating(true);
    setFailure(null);
    locate(
      (point) => {
        setLocating(false);
        if (isUsablePin(point)) setPin(point);
        else setFailure('unavailable');
      },
      (why) => {
        setLocating(false);
        setFailure(why);
      },
    );
  }, [locate, setPin]);

  const setLinkText = useCallback((text: string) => {
    setLinkTextState(text);
    setLinkFailure(null);
  }, []);

  /**
   * Ask the reader about the pasted link. The reference for a short plus code is
   * the point on screen: the branch's own pin when it has one, otherwise the map
   * the dashboard is showing.
   */
  const resolveLink = useCallback(() => {
    const link = linkText.trim();
    if (!link || linkBusy) return;
    setLinkBusy(true);
    setLinkFailure(null);
    void resolveMapsLink(link, pin ?? DEFAULT_CENTER).then((answer) => {
      setLinkBusy(false);
      if (typeof answer === 'string') {
        setLinkFailure(answer);
        return;
      }
      setPin(answer.point);
      setLinkApproximate(answer.approximate);
      setExactFromLink(!answer.approximate);
    });
  }, [linkBusy, linkText, pin, setPin]);

  const latFailure = useMemo(() => coordinateFailure('lat', latText), [latText]);
  const lonFailure = useMemo(() => coordinateFailure('lon', lonText), [lonText]);
  const point = useMemo(() => pointFromCoordinateText(latText, lonText), [latText, lonText]);
  // A pair the two fields accept one at a time and refuse together: 0, 0 is
  // where a device sits before it has a fix, never a shop.
  const pairFailure = useMemo<CoordinateFailure | null>(
    () => (!latFailure && !lonFailure && point === null ? 'zeroPoint' : null),
    [latFailure, lonFailure, point],
  );

  return {
    pin,
    locating,
    failure,
    setPin,
    clear,
    useMyLocation,
    latText,
    lonText,
    setLatText: setLatTextValue,
    setLonText: setLonTextValue,
    latTouched,
    lonTouched,
    latFailure,
    lonFailure,
    pairFailure,
    draft: point,
    linkText,
    setLinkText,
    linkBusy,
    linkFailure,
    linkApproximate,
    exactFromLink,
    resolveLink,
  };
}
