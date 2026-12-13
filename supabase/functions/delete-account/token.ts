// The subject of a JWT, read without verifying it.
//
// It answers one question only: "was the login this token names already
// deleted?", so a phone retrying after a lost answer hears that the account is
// gone instead of an error. It never decides whose login is deleted: that id
// comes from the auth server (deps.caller), which verifies the signature.
export function tokenSubject(jwt: string): string | null {
  const parts = jwt.split(".");
  if (parts.length !== 3) return null;
  try {
    const payload = JSON.parse(new TextDecoder().decode(base64Url(parts[1]))) as {
      sub?: unknown;
    };
    return typeof payload.sub === "string" && payload.sub.length > 0 ? payload.sub : null;
  } catch {
    return null;
  }
}

function base64Url(part: string): Uint8Array {
  const padded = part
    .replace(/-/g, "+")
    .replace(/_/g, "/")
    .padEnd(Math.ceil(part.length / 4) * 4, "=");
  const raw = atob(padded);
  return Uint8Array.from(raw, (c) => c.charCodeAt(0));
}
