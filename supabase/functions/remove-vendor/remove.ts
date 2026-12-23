// remove-vendor: the console's "remove this shop", the whole of it.
//
// Two halves that cannot be one call. The shop itself is removed by the
// database function admin_remove_vendor (0238): it re-checks the admin role at
// write time, refuses a shop that has an order, a promo code or a linked rider,
// and answers with the logins whose only shop this was. The logins are a second
// call because removing one is an auth admin API call and cannot happen in SQL
// (0174); this function makes it with the service role, which a browser must
// never hold.
//
// The shop is removed first and the logins second, and that order is the point.
// A login deleted before the shop would leave a shop nobody can sign in to; a
// login left behind after the shop is an address that stays taken and nothing
// else. So a login delete that fails is reported, not retried, and the shop is
// gone either way: the screen says which half happened.
//
// The browser is not trusted for any of it. The role is asked of user_roles on
// the caller's own token, the removal runs on that token, and every login the
// database names is re-read on the service key before it is deleted: an address
// on the internal domain, no shop of its own any more, no admin role, no rider
// row, no order of its own. A login that fails any of those is left alone.

export const CORS_HEADERS: Record<string, string> = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
  "Access-Control-Max-Age": "86400",
};

/** The domain every shop login lives on (create-vendor-login's rules.ts). */
export const INTERNAL_DOMAIN = "marketak.internal";

/** The role check's three answers: yes, no, and "the question could not be asked". */
export type AdminAnswer = true | false | "error";

/** What the database's removal answered, in the words this function maps. */
export type ShopAnswer =
  | {
    ok: true;
    logins: string[];
  }
  | {
    ok: false;
    code: "not_admin" | "no_vendor" | "has_orders" | "has_promos" | "has_riders" | "failed";
    /** Goes to the function log, never to the browser. */
    cause?: string;
  };

/** What a login looks like before it is deleted, read on the service key. */
export interface LoginFacts {
  email: string | null;
  /** Still a member of some shop. The database filters this; this is the check. */
  ownsShop: boolean;
  isAdmin: boolean;
  isRider: boolean;
  hasOrders: boolean;
}

export interface Deps {
  /** The uid the auth server itself confirms for this token, or null. */
  caller(jwt: string): Promise<string | null>;
  isAdmin(jwt: string, uid: string): Promise<AdminAnswer>;
  /** admin_remove_vendor, on the caller's own token. */
  removeShop(jwt: string, vendorId: string): Promise<ShopAnswer>;
  /** The login's address and what else it is, on the service key. */
  loginFacts(userId: string): Promise<LoginFacts | null>;
  /** Deletes the login. false when the admin call failed. */
  deleteLogin(userId: string): Promise<boolean>;
}

export type Log = (line: string) => void;

export interface Answer {
  status: number;
  body: Record<string, unknown>;
}

function refuse(status: number, error: string): Answer {
  return { status, body: { error } };
}

export function bearerToken(req: Request): string | null {
  const header = req.headers.get("Authorization") ?? "";
  const match = /^Bearer\s+(.+)$/i.exec(header.trim());
  return match ? match[1].trim() : null;
}

/**
 * Whether this login may go with the shop. Everything here is a reason to leave
 * it alone: an address a person could be using, a shop it still runs, an admin
 * role, a rider row, or an order of its own. The database only names logins it
 * believes are orphaned shop logins, and this is the second reader of that fact.
 */
export function mayBeRemoved(facts: LoginFacts | null): boolean {
  if (!facts) return false;
  const email = (facts.email ?? "").trim().toLowerCase();
  if (!email.endsWith(`@${INTERNAL_DOMAIN}`)) return false;
  return !facts.ownsShop && !facts.isAdmin && !facts.isRider && !facts.hasOrders;
}

/** The refusal the screen words, from the database's own code. */
function shopRefusal(answer: ShopAnswer & { ok: false }, log: Log): Answer {
  if (answer.cause) log(`remove-vendor: the removal call failed: ${answer.cause}`);
  if (answer.code === "not_admin") return refuse(403, "not_admin");
  if (answer.code === "no_vendor") return refuse(404, "vendor_not_found");
  if (answer.code === "has_orders") return refuse(409, "has_orders");
  if (answer.code === "has_promos") return refuse(409, "has_promos");
  if (answer.code === "has_riders") return refuse(409, "has_riders");
  return refuse(502, "remove_failed");
}

export async function removeVendor(
  req: Request,
  deps: Deps,
  log: Log = () => {},
): Promise<Answer> {
  if (req.method === "OPTIONS") return { status: 204, body: {} };
  if (req.method !== "POST") return refuse(405, "method_not_allowed");

  const jwt = bearerToken(req);
  if (!jwt) return refuse(401, "missing_session");

  let caller: string | null;
  try {
    caller = await deps.caller(jwt);
  } catch (e) {
    log(`remove-vendor: the auth server call failed: ${(e as Error).message}`);
    return refuse(502, "auth_unreachable");
  }
  if (!caller) return refuse(401, "bad_session");

  const admin = await deps.isAdmin(jwt, caller);
  if (admin === "error") {
    log(`remove-vendor: the role check could not be read for ${caller}`);
    return refuse(502, "role_check_failed");
  }
  if (!admin) return refuse(403, "not_admin");

  let body: { vendor_id?: unknown };
  try {
    body = (await req.json()) as typeof body;
  } catch {
    return refuse(400, "bad_body");
  }
  const vendorId = typeof body.vendor_id === "string" ? body.vendor_id.trim() : "";
  if (vendorId === "") return refuse(400, "bad_vendor");

  const removed = await deps.removeShop(jwt, vendorId);
  if (!removed.ok) return shopRefusal(removed, log);

  const loginsRemoved: string[] = [];
  const loginsKept: string[] = [];
  for (const userId of removed.logins) {
    const facts = await deps.loginFacts(userId);
    const email = (facts?.email ?? "").trim();
    if (!mayBeRemoved(facts)) {
      log(`remove-vendor: login ${userId} was left alone, it is more than this shop`);
      if (email !== "") loginsKept.push(email);
      continue;
    }
    if (await deps.deleteLogin(userId)) {
      log(`remove-vendor: removed the login ${email} of ${vendorId}, asked by ${caller}`);
      loginsRemoved.push(email);
    } else {
      log(`remove-vendor: the login ${email} of ${vendorId} could not be removed`);
      loginsKept.push(email);
    }
  }

  return {
    status: 200,
    body: { removed: true, logins_removed: loginsRemoved, logins_kept: loginsKept },
  };
}
