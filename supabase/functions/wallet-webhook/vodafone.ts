// The one place the Vodafone Cash message format lives.
//
// Ali's two real samples, forwarded 21 Dec 2026, are the only evidence anyone
// has of what these messages say. Everything here is read off them and nothing
// is guessed: a field that is not in the text comes back null, and the message
// is marked partial rather than filled in with a plausible value. A guessed
// amount is a wrong order marked paid, which is the one outcome this whole
// feature exists to prevent.
//
// The incoming message, as it arrives (Arabic, right to left):
//
//   تم استلام مبلغ 5 جنيه من رقم 01010073990 المسجل بإسم Abdelrahman W Elgammal
//   على رقم محفظتك  01025846123. رصيدك الحالي: 5.07 جنيه
//   تاريخ العملية: 13:34 26-12-21   رقم العملية: 027097061332
//
// and the sender's own copy of the same transfer begins تم تحويل, carries the
// SENDER's balance and the same رقم العملية (027097061332 on both sides - which
// is why the transaction code can be the match key). That copy is never a
// payment for us, so it is recognised only to be kept out of matching.
//
// The date inside the message is yy-mm-dd: 26-12-21 is 21 December 2026, not
// 26 December 2021.

export type TransferKind = "incoming" | "outgoing" | "unknown";
export type ParseStatus = "parsed" | "partial" | "unparsed";

export interface ParsedTransfer {
  kind: TransferKind;
  status: ParseStatus;
  /** money in piasters, like every other amount in the schema */
  amountPiasters: number | null;
  payerWallet: string | null;
  payerName: string | null;
  payeeWallet: string | null;
  balancePiasters: number | null;
  reference: string | null;
  /** the operation time as an instant, read in the wallet's own timezone */
  messageAt: string | null;
  /** which fields were missing, for the admin queue */
  notes: string[];
}

const ARABIC_INDIC = /[\u0660-\u0669\u06F0-\u06F9]/g;

/** Arabic-Indic and Eastern Arabic digits to ASCII, whitespace collapsed. */
export function normalise(text: string): string {
  return text
    .replace(ARABIC_INDIC, (d) => {
      const code = d.charCodeAt(0);
      const base = code >= 0x06f0 ? 0x06f0 : 0x0660;
      return String(code - base);
    })
    .replace(/[\u00a0\u200f\u200e]/g, " ")
    .replace(/\s+/g, " ")
    .trim();
}

/** "5.07" -> 507, without floating point: the decimal is moved, not multiplied. */
export function toPiasters(value: string | undefined | null): number | null {
  if (!value) return null;
  const m = /^([0-9]+)(?:\.([0-9]{1,2}))?$/.exec(value.trim());
  if (!m) return null;
  const whole = Number(m[1]);
  const cents = Number((m[2] ?? "").padEnd(2, "0"));
  return whole * 100 + cents;
}

function digits(value: string | undefined | null): string | null {
  if (!value) return null;
  const only = value.replace(/[^0-9]/g, "");
  return only === "" ? null : only;
}

/**
 * The wallet's clock is Africa/Cairo, which is +02:00 in winter and +03:00
 * while Egypt keeps summer time, so the offset is read for the date in the
 * message rather than assumed. Two passes: the offset at the guessed instant,
 * then the offset at the corrected one.
 */
export function cairoInstant(local: string, timeZone = "Africa/Cairo"): string | null {
  const asUtc = Date.parse(`${local}Z`);
  if (Number.isNaN(asUtc)) return null;
  const offset = (at: number) => {
    const parts = new Intl.DateTimeFormat("en-US", {
      timeZone,
      hour12: false,
      year: "numeric",
      month: "2-digit",
      day: "2-digit",
      hour: "2-digit",
      minute: "2-digit",
      second: "2-digit",
    }).formatToParts(new Date(at));
    const get = (type: string) => Number(parts.find((p) => p.type === type)?.value);
    const wall = Date.UTC(
      get("year"),
      get("month") - 1,
      get("day"),
      get("hour") % 24,
      get("minute"),
      get("second"),
    );
    return wall - at;
  };
  const first = offset(asUtc);
  const instant = asUtc - first;
  const second = offset(instant);
  return new Date(instant - (second - first)).toISOString();
}

/**
 * Read one SMS. This is the only function that knows the format; everything
 * else in this function deals in the parsed shape.
 */
export function parseVodafoneCashMessage(raw: string, timeZone = "Africa/Cairo"): ParsedTransfer {
  const text = normalise(raw ?? "");
  const empty: ParsedTransfer = {
    kind: "unknown",
    status: "unparsed",
    amountPiasters: null,
    payerWallet: null,
    payerName: null,
    payeeWallet: null,
    balancePiasters: null,
    reference: null,
    messageAt: null,
    notes: [],
  };
  if (text === "") return empty;

  const incoming = /استلام\s+مبلغ/.test(text);
  const outgoing = /تم\s+تحويل/.test(text);
  if (!incoming && !outgoing) return empty;

  const amount = /استلام\s+مبلغ\s+([0-9]+(?:\.[0-9]+)?)\s*جنيه/.exec(text);
  const payer = /من\s+رقم\s+([0-9][0-9\s-]{5,25})/.exec(text);
  const payerName = /المسجل\s+ب[إا]سم\s+(.+?)\s+على\s+رقم\s+محفظتك/.exec(text);
  const payee = /محفظتك\s*:?\s*([0-9][0-9\s-]{5,25})/.exec(text);
  // the incoming message says "رصيدك الحالي", the sender's copy says
  // "رصيد حسابك فى فودافون كاش الحالي"; both are that wallet's balance after
  const balance = /رصيدك\s+الحالي\s*:?\s*([0-9]+(?:\.[0-9]+)?)/.exec(text) ??
    /رصيد\s+حسابك[^0-9]*([0-9]+(?:\.[0-9]+)?)/.exec(text);
  const reference = /رقم\s+العملية\s*:?\s*([0-9]{6,20})/.exec(text);
  const when = /تاريخ\s+العملية\s*:?\s*([0-9]{2}):([0-9]{2})\s+([0-9]{2})-([0-9]{2})-([0-9]{2})/
    .exec(text);

  const notes: string[] = [];
  const amountPiasters = toPiasters(amount?.[1]);
  const payerWallet = digits(payer?.[1]);
  const payeeWallet = digits(payee?.[1]);
  const balancePiasters = toPiasters(balance?.[1]);
  const ref = reference?.[1] ?? null;

  let messageAt: string | null = null;
  if (when) {
    // yy-mm-dd, year first: 26-12-21 is 21 December 2026
    const [, hh, mm, yy, mo, dd] = when;
    messageAt = cairoInstant(
      `20${yy}-${mo}-${dd}T${hh}:${mm}:00`,
      timeZone,
    );
    if (messageAt === null) notes.push("message_at");
  } else {
    notes.push("message_at");
  }
  if (amountPiasters === null) notes.push("amount");
  if (payerWallet === null) notes.push("payer_wallet");
  if (payeeWallet === null) notes.push("payee_wallet");
  if (balancePiasters === null) notes.push("balance");
  if (ref === null) notes.push("reference");

  // The sender's copy is a different transfer in one direction only: it names
  // their balance, never ours. It is kept, never matched.
  if (!incoming && outgoing) {
    return {
      ...empty,
      kind: "outgoing",
      status: amountPiasters === null ? "unparsed" : "partial",
      amountPiasters,
      payeeWallet: digits(/لرقم\s+([0-9][0-9\s-]{5,25})/.exec(text)?.[1]),
      balancePiasters,
      reference: ref,
      messageAt,
      notes: ["not_an_incoming_transfer"],
    };
  }

  const missingAmountOrWallet = amountPiasters === null || payerWallet === null;
  const missingReference = ref === null;
  const status: ParseStatus = missingAmountOrWallet || missingReference ? "partial" : "parsed";

  return {
    kind: "incoming",
    status,
    amountPiasters,
    payerWallet,
    payerName: payerName?.[1]?.trim() ?? null,
    payeeWallet,
    balancePiasters,
    reference: ref,
    messageAt,
    notes,
  };
}
