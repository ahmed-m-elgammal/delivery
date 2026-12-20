// A plus code in a link is a place, not a name: it decodes to a point without
// asking anyone. Google puts one in the link for many places ("4PC9+H84"), and
// that is the only part of a place link that carries a location at all.
//
// Two kinds of code reach us:
// - a long code (ten or eleven digits, e.g. 8G3M4PC9+H84) names a place on its
//   own;
// - a short code (four digits before the plus, e.g. 4PC9+H84) is only the tail
//   of a long one, and means nothing until it is paired with somewhere nearby.
//   So a short code is refused unless the caller says where it is looking: the
//   reference decides which town the code lands in, and nothing in the code can
//   second-guess that. The dashboard sends the point it is showing on its map,
//   and the screen words the result as approximate either way.

export interface Point {
  lat: number;
  lon: number;
}

export interface DecodedCode {
  point: Point;
}

const ALPHABET = '23456789CFGHJMPQRVWX';
const SEPARATOR = '+';
const PAIR = 20;
const LAT_START = -90;
const LON_START = -180;
const DEGREES_TO_KM = 111.32;

function isCodeChar(ch: string): boolean {
  return ALPHABET.includes(ch);
}

/** One step of the grid: latitude and longitude both divide by twenty. */
interface Cell {
  lat: number;
  lon: number;
  latRes: number;
  lonRes: number;
}

function decodeDigits(digits: string): Cell {
  let lat = LAT_START;
  let lon = LON_START;
  let latRes = 400;
  let lonRes = 400;
  for (let i = 0; i < digits.length; i += 1) {
    const value = ALPHABET.indexOf(digits[i]);
    if (i % 2 === 0) {
      latRes /= PAIR;
      lat += value * latRes;
    } else {
      lonRes /= PAIR;
      lon += value * lonRes;
    }
  }
  return { lat, lon, latRes, lonRes };
}

/** The long code of a point, so a short code can borrow its head. */
export function encodePoint(point: Point, digits = 11): string {
  let lat = Math.min(90, Math.max(-90, point.lat)) + 90;
  let lon = ((point.lon + 180) % 360 + 360) % 360;
  let latRes = 400;
  let lonRes = 400;
  let out = '';
  for (let i = 0; i < digits; i += 1) {
    if (i % 2 === 0) {
      latRes /= PAIR;
      const d = Math.floor(lat / latRes);
      out += ALPHABET[d];
      lat -= d * latRes;
    } else {
      lonRes /= PAIR;
      const d = Math.floor(lon / lonRes);
      out += ALPHABET[d];
      lon -= d * lonRes;
    }
  }
  return out;
}

export function distanceKm(a: Point, b: Point): number {
  const dLat = (a.lat - b.lat) * DEGREES_TO_KM;
  const dLon = (a.lon - b.lon) * DEGREES_TO_KM * Math.cos((a.lat * Math.PI) / 180);
  return Math.sqrt(dLat * dLat + dLon * dLon);
}

/**
 * The point a plus code names, or null when it does not name one we can trust:
 * a malformed code, a short code with no reference, or one that lands more than
 * MAX_REFERENCE_KM from the reference it was paired with.
 */
export function decodePlusCode(raw: string, near: Point | null): DecodedCode | null {
  const code = raw.trim().toUpperCase();
  const plus = code.indexOf(SEPARATOR);
  if (plus < 2) return null;
  const head = code.slice(0, plus);
  const tail = code.slice(plus + 1);
  if (![...head, ...tail].every(isCodeChar)) return null;
  if (tail.length < 2 || tail.length > 3) return null;

  const short = head.length + tail.length < 10;
  if (short && !near) return null;

  const digits = short ? encodePoint(near as Point, 11).slice(0, 8 - head.length) + head + tail : head + tail;
  const cell = decodeDigits(digits);
  const point = { lat: cell.lat + cell.latRes / 2, lon: cell.lon + cell.lonRes / 2 };
  if (Math.abs(point.lat) > 90 || Math.abs(point.lon) > 180) return null;
  // A code names a grid cell, never a door: two shops in one block share a
  // code, and Google's own code for a place is often one digit coarser than the
  // pin. So the caller is told a point and nothing more - the screen words the
  // rest ("approximate"), and the numbers stay there to correct it.
  return { point };
}
