// The gateway signs every webhook with HMAC-SHA256 over the raw body followed
// by the X-Timestamp header, hex, and hands the timestamp in the same request.
// The docs are explicit about the order (payload, then timestamp) and about the
// body being the raw bytes, before any JSON parsing - re-serialising the parsed
// object would change key order and break the signature.
//
// An unsigned, stale or malformed request is refused. A stale one matters as
// much as an unsigned one: a captured body replayed tomorrow would otherwise
// pass the signature check, because the signature covers the timestamp the
// sender chose.

export interface SignatureHeaders {
  signature: string | null;
  timestamp: string | null;
}

const encoder = new TextEncoder();

function toHex(buffer: ArrayBuffer): string {
  return Array.from(new Uint8Array(buffer))
    .map((b) => b.toString(16).padStart(2, "0"))
    .join("");
}

/** Constant-time comparison of two hex strings. */
export function sameHex(a: string, b: string): boolean {
  const left = a.trim().toLowerCase();
  const right = b.trim().toLowerCase();
  if (left.length !== right.length) return false;
  let diff = 0;
  for (let i = 0; i < left.length; i++) diff |= left.charCodeAt(i) ^ right.charCodeAt(i);
  return diff === 0;
}

export async function sign(secret: string, body: string, timestamp: string): Promise<string> {
  const key = await crypto.subtle.importKey(
    "raw",
    encoder.encode(secret),
    { name: "HMAC", hash: "SHA-256" },
    false,
    ["sign"],
  );
  const mac = await crypto.subtle.sign("HMAC", key, encoder.encode(body + timestamp));
  return toHex(mac);
}

/**
 * Why a request was refused, or null when it is good. `maxAgeSeconds` bounds
 * how old a timestamp may be; the gateway retries for two days, and a retry
 * re-signs with a fresh timestamp, so a short window costs nothing.
 */
export async function signatureProblem(
  secret: string,
  body: string,
  headers: SignatureHeaders,
  nowSeconds = Math.floor(Date.now() / 1000),
  maxAgeSeconds = 300,
): Promise<string | null> {
  if (!secret) return "no_signing_key";
  if (!headers.signature) return "unsigned";
  if (!headers.timestamp) return "no_timestamp";
  if (!/^[0-9]{1,12}$/.test(headers.timestamp)) return "bad_timestamp";
  const age = Math.abs(nowSeconds - Number(headers.timestamp));
  if (age > maxAgeSeconds) return "stale";
  const expected = await sign(secret, body, headers.timestamp);
  return sameHex(expected, headers.signature) ? null : "bad_signature";
}
