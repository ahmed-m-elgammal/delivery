// Coordinates typed by hand, as a second way into the pin.
//
// The map and the two fields write the same point: a tap or a drag fills the
// fields, and a pair typed into them moves the pin. This file is the part both
// paths agree on - what a typed number is, and what the screen says when it is
// not one. Nothing here decides where a shop is; a valid pair in the wrong
// place is still the admin's call, which is the same line geo.ts draws.
import { isUsablePin, type GeoPoint } from './geo.ts';

export type CoordinateAxis = 'lat' | 'lon';

/** Why a field cannot be turned into a point, worded by the screen. */
export type CoordinateFailure = 'required' | 'notNumber' | 'latRange' | 'lonRange' | 'zeroPoint';

const MAX_LAT = 90;
const MAX_LON = 180;
/** A decimal as typed: -31.12, +31, .5, 31. Anything else is not a number. */
const DECIMAL = /^[-+]?(\d+(\.\d*)?|\.\d+)$/;
/** What separates the two halves of a pasted pair: a comma, a space, a semicolon. */
const PAIR_SEPARATORS = /[\s,;]+/;

/** One typed number, or null when the text is not one. */
export function parseCoordinate(raw: string): number | null {
  const text = raw.trim();
  if (!DECIMAL.test(text)) return null;
  const value = Number(text);
  return Number.isFinite(value) ? value : null;
}

/**
 * A pasted pair is two fields, not one: "31.1219107, 33.7188376" in either
 * field fills both. The order is the map's order everywhere in this app,
 * latitude first, so a pair is never guessed the other way round.
 */
export function splitCoordinatePair(raw: string): { lat: string; lon: string } | null {
  const parts = raw.trim().split(PAIR_SEPARATORS).filter((part) => part !== '');
  if (parts.length !== 2) return null;
  if (parseCoordinate(parts[0]) === null || parseCoordinate(parts[1]) === null) return null;
  return { lat: parts[0], lon: parts[1] };
}

/** What the screen says about one field. Empty is a gap, not a zero. */
export function coordinateFailure(axis: CoordinateAxis, raw: string): CoordinateFailure | null {
  const text = raw.trim();
  if (text === '') return 'required';
  const value = parseCoordinate(text);
  if (value === null) return 'notNumber';
  if (axis === 'lat' && Math.abs(value) > MAX_LAT) return 'latRange';
  if (axis === 'lon' && Math.abs(value) > MAX_LON) return 'lonRange';
  return null;
}

/**
 * The point the two fields make, or null while either is not a usable number.
 * (0, 0) is refused like everywhere else: it is what a device reports before it
 * has a fix, not a shop.
 */
export function pointFromCoordinateText(latText: string, lonText: string): GeoPoint | null {
  const lat = parseCoordinate(latText);
  const lon = parseCoordinate(lonText);
  if (lat === null || lon === null) return null;
  const point = { lat, lon };
  return isUsablePin(point) ? point : null;
}
