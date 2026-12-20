// What a pasted Google Maps link actually carries.
//
// A link is one of three things, and the difference matters more than the
// parsing: it can carry the pin (the map centred on a point, a directions
// destination, a place with its plus code), it can carry a place but no pin
// (a place page whose only locator is a name and an id), or it can carry no
// place at all (a search, a list, a photo). Only the first kind can fill a
// branch's point. The other two are refused, because a plausible-looking pin
// taken from a place name is worse than no pin: a rider knocks on the wrong
// door and the shop never learns why.
import { decodePlusCode, type Point } from './plusCode.ts';

export type LinkFailure = 'no_pin' | 'needs_reference';

export interface LinkPoint {
  point: Point;
  /** Coordinates written in the link, or a plus code decoded from it. */
  source: 'coordinates' | 'plus_code';
  /** True for a decoded plus code: the block, not the door. The screen says so. */
  approximate: boolean;
}

/** "lat,lng" as Google writes it, in a query value or after an @. */
const PAIR = /(-?\d{1,3}(?:\.\d+)?)\s*[, ]\s*(-?\d{1,3}(?:\.\d+)?)/;
/** The pin inside a data= segment: !3d<lat>!4d<lng>. */
const DATA_PIN = /!3d(-?\d{1,3}(?:\.\d+)?)!4d(-?\d{1,3}(?:\.\d+)?)/;
/** A dropped pin in a path: /maps/@<lat>,<lng>,<zoom>. */
const AT_PIN = /^\/maps\/@(-?\d{1,3}(?:\.\d+)?),(-?\d{1,3}(?:\.\d+)?)/;
/** A plus code as Google writes it in a link: 4PC9+H84, 8G3M4PC9+H84. */
const PLUS_CODE = /\b([23456789CFGHJMPQRVWX]{2,8}\+[23456789CFGHJMPQRVWX]{2,3})\b/i;
/** Query values that name a point rather than a place. */
const POINT_PARAMS = ['q', 'll', 'center', 'destination', 'daddr', 'saddr', 'sll', 'query'];

function usable(lat: number, lon: number): Point | null {
  if (!Number.isFinite(lat) || !Number.isFinite(lon)) return null;
  if (Math.abs(lat) > 90 || Math.abs(lon) > 180) return null;
  // (0, 0) is what a device reports before it has a fix, never a shop.
  if (lat === 0 && lon === 0) return null;
  return { lat, lon };
}

function fromPair(text: string): Point | null {
  const match = PAIR.exec(text);
  if (!match) return null;
  return usable(Number(match[1]), Number(match[2]));
}

/**
 * The pin a resolved Google Maps URL carries, or the reason it carries none.
 * `near` is the reference a short plus code is paired with: the branch's own
 * point when it has one, or the map the dashboard is showing.
 */
export function pointFromMapsUrl(raw: string, near: Point | null): LinkPoint | LinkFailure {
  let url: URL;
  try {
    url = new URL(raw);
  } catch {
    return 'no_pin';
  }

  // 1. A pin written as two numbers, in the order the maps app writes them.
  const dataPin = DATA_PIN.exec(url.pathname + url.search + url.hash);
  if (dataPin) {
    const point = usable(Number(dataPin[1]), Number(dataPin[2]));
    if (point) return { point, source: 'coordinates', approximate: false };
  }
  // Only /maps/@ is a dropped pin. The @ in a /place/ or /search/ address is
  // wherever the camera happened to be - Google writes a default viewport into
  // links shared from a machine with no location - so it is not the shop.
  const atPin = AT_PIN.exec(url.pathname);
  if (atPin) {
    const point = usable(Number(atPin[1]), Number(atPin[2]));
    if (point) return { point, source: 'coordinates', approximate: false };
  }
  for (const name of POINT_PARAMS) {
    const value = url.searchParams.get(name);
    if (!value) continue;
    // a query value can be "31.1,33.7" or "31.1 33.7"; a place name has no pair
    const point = fromPair(value);
    if (point) return { point, source: 'coordinates', approximate: false };
  }

  // 2. A plus code, which is a place written as a grid reference. It is exact
  // to its cell and no further, so the screen is told how wide the cell is.
  const plus = PLUS_CODE.exec(decodeURIComponent(url.pathname));
  if (plus) {
    const decoded = decodePlusCode(plus[1], near);
    if (decoded) {
      return { point: decoded.point, source: 'plus_code', approximate: true };
    }
    // the code is there but cannot be placed: a short code with nothing to pair
    // it with, or one that lands far from the reference. Both are refusals, not
    // a reason to look for a name instead.
    return 'needs_reference';
  }

  // 3. A place page with no pin and no code: a name and an id, nothing to place.
  return 'no_pin';
}
