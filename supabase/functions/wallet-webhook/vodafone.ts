// The one place a Vodafone Cash message is read.
//
// There are two templates, not one translated. The Arabic one is a Vodafone to
// Vodafone transfer (Ali's 21 Dec 2026 sample). The English sample he forwarded
// (26 May 2026) arrived by InstaPay into his own Vodafone Cash: InstaPay is out
// of scope as a payment route (Ali, 21 Dec 2026), but it is the only English
// message anyone has and it is what the English reader is written against.
//
// The English reader stays because Vodafone sometimes sends its own messages in
// English (Ali, at the start), so an English wallet transfer is still possible.
// We have not seen one for a Vodafone to Vodafone transfer, so that wording is
// unconfirmed - which is why the reader anchors on the stable tokens only (EGP,
// Ref, Available Balance, Received) and stays loose around them, and why
// anything it cannot read lands in the queue rather than being dropped. The
// queue and the salvage pass are the whole point of keeping it.
//
// Every row also stores which reader read it (0245), so a message nobody could
// read is visible as such rather than looking like an ordinary payment.
//
//   Arabic:  تم استلام مبلغ 5 جنيه من رقم 01010073990 ... رقم العملية: 027097061332
//   English: May 26, 2026 6:43:39 PM: Received EGP300 from 00201000911654 to
//            Mobile Account Number 9865. Ref: 020340914991 Available Balance: 301.24
//            (a different Vodafone account's message, not Ali's wallet's)
//
// What is shared, because it must not drift:
//   - normalise()      Arabic-Indic digits and whitespace
//   - toPiasters()     money, moved by two decimal places, never multiplied
//   - canonicalPhone() a payer number compares equal whichever template wrote it
//   - cairoInstant()   the wallet's clock, read in Africa/Cairo for the date
//
// What the English template does NOT say: which wallet received the money. "to
// Mobile Account Number 9865" is a four digit account number, not the wallet, so
// payeeWallet is null there rather than a guess. Everything that reads it has to
// tolerate null (the balance chain falls back to the device).
//
// A message matching neither reader is `unparsed`, keeps its raw text, and goes
// to the admin queue. It is never treated as a non-payment and never dropped: an
// unread English payment silently ignored means the customer's money is with Ali
// and their order sits unpaid with no record of why.

export type TransferKind = "incoming" | "outgoing" | "unknown";
export type ParseStatus = "parsed" | "partial" | "unparsed";
export type TransferTemplate = "arabic" | "english" | "unknown";

export interface ParsedTransfer {
  kind: TransferKind;
  status: ParseStatus;
  /** which template was recognised, so a person reading the queue knows */
  template: TransferTemplate;
  amountPiasters: number | null;
  payerWallet: string | null;
  payerName: string | null;
  /** null in the English template: it names an account number, not the wallet */
  payeeWallet: string | null;
  balancePiasters: number | null;
  reference: string | null;
  messageAt: string | null;
  /** which fields were missing, for the admin queue */
  notes: string[];
}

const ARABIC_INDIC = /[\u0660-\u0669\u06F0-\u06F9]/g;
const MONEY = "([0-9]+(?:\\.[0-9]+)?)";
const CURRENCY = "(?:جنيه|ج\\s*\\.\\s*م|EGP|L\\.?E|LE|pounds?|livres?)";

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

/**
 * One canonical payer number for both templates: an Egyptian mobile is
 * 01xxxxxxxxx. "00201000911654" and "+20 100 091 1654" are both "01000911654",
 * and the declared-wallet comparison depends on that.
 */
export function canonicalPhone(raw: string | null | undefined): string | null {
  if (!raw) return null;
  let digitsOnly = raw.replace(/[^0-9]/g, "");
  if (digitsOnly === "") return null;
  if (digitsOnly.startsWith("0020")) digitsOnly = digitsOnly.slice(2);
  else if (digitsOnly.startsWith("00")) digitsOnly = digitsOnly.slice(2);
  if (digitsOnly.startsWith("20") && digitsOnly.length >= 12) {
    digitsOnly = `0${digitsOnly.slice(2)}`;
  }
  if (/^1[0125][0-9]{8}$/.test(digitsOnly)) return `0${digitsOnly}`;
  return digitsOnly;
}

/** Every Egyptian mobile in the text, canonical, in order, without repeats. */
function phonesIn(text: string): string[] {
  const found = text.match(/(?:\+?20|0020|0)?1[0125][0-9]{8}(?![0-9])/g) ?? [];
  const canonical = found.map((p) => canonicalPhone(p)).filter((p): p is string => p !== null);
  return [...new Set(canonical)];
}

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

/** The English template's date: "May 26, 2026 6:43:39 PM". */
const MONTHS: Record<string, number> = {
  jan: 1,
  feb: 2,
  mar: 3,
  apr: 4,
  may: 5,
  jun: 6,
  jul: 7,
  aug: 8,
  sep: 9,
  oct: 10,
  nov: 11,
  dec: 12,
};

function englishInstant(text: string, timeZone: string): string | null {
  const m =
    /([A-Za-z]{3,9})\s+([0-9]{1,2}),\s*([0-9]{4})\s+([0-9]{1,2}):([0-9]{2}):([0-9]{2})\s*([APap][Mm])/
      .exec(text);
  if (!m) return null;
  const month = MONTHS[m[1].slice(0, 3).toLowerCase()];
  if (!month) return null;
  let hour = Number(m[4]) % 12;
  if (m[7].toLowerCase() === "pm") hour += 12;
  const pad = (n: number) => String(n).padStart(2, "0");
  return cairoInstant(
    `${m[3]}-${pad(month)}-${pad(Number(m[2]))}T${pad(hour)}:${m[5]}:${m[6]}`,
    timeZone,
  );
}

export function detectTemplate(text: string): TransferTemplate {
  // the English template is recognised by its own furniture, not by the script
  // alone: a month-name date, a "Ref:" label, or "Received ... EGP"
  if (/\b(?:Received|Ref:|Available Balance|Mobile Account Number)\b/i.test(text)) return "english";
  if (/استلام\s+مبلغ|رقم\s+العملية|رصيدك\s+الحالي|تم\s+تحويل/.test(text)) return "arabic";
  return "unknown";
}

function base(template: TransferTemplate): ParsedTransfer {
  return {
    kind: "unknown",
    status: "unparsed",
    template,
    amountPiasters: null,
    payerWallet: null,
    payerName: null,
    payeeWallet: null,
    balancePiasters: null,
    reference: null,
    messageAt: null,
    notes: [],
  };
}

/** The Arabic template: labels, a yy-mm-dd date, and both wallets written out. */
function readArabic(text: string, timeZone: string): ParsedTransfer {
  const out = base("arabic");
  const wallets = phonesIn(text);
  const amount = new RegExp(`استلام\\s+مبلغ\\s+${MONEY}\\s*${CURRENCY}`).exec(text)?.[1];
  const payer = /من\s+رقم\s+([0-9][0-9\s-]{5,25})/.exec(text)?.[1];
  const payee = /محفظتك\s*:?\s*([0-9][0-9\s-]{5,25})/.exec(text)?.[1];
  const labelledBalance = new RegExp(`رصيدك\\s+الحالي\\s*:?\\s*${MONEY}`).exec(text)?.[1];
  const ref = /رقم\s+العملية\s*:?\s*([0-9]{6,20})/.exec(text)?.[1];
  const when = /([0-9]{2}):([0-9]{2})\s+([0-9]{2})-([0-9]{2})-([0-9]{2})/.exec(text);

  out.amountPiasters = toPiasters(amount);
  out.payerWallet = canonicalPhone(payer) ?? wallets[0] ?? null;
  out.payeeWallet = canonicalPhone(payee) ?? (wallets.length >= 2 ? wallets[1] : null);
  out.payerName = /المسجل\s+ب[إا]سم\s+(.+?)\s+على\s+رقم\s+محفظتك/.exec(text)?.[1]?.trim() ?? null;
  out.balancePiasters = toPiasters(labelledBalance);
  out.reference = ref ?? null;
  if (when) {
    const [, hh, mm, yy, mo, dd] = when;
    out.messageAt = cairoInstant(`20${yy}-${mo}-${dd}T${hh}:${mm}:00`, timeZone);
  }

  const outgoing = /تم\s+تحويل/.test(text) && !/استلام\s+مبلغ/.test(text);
  out.kind = outgoing ? "outgoing" : wallets.length > 0 ? "incoming" : "unknown";
  if (outgoing) {
    // the sender's copy names THEIR balance, never ours: kept for the record,
    // never compared with an incoming message's balance
    const theirBalance = new RegExp(`رصيد\\s+حسابك[^0-9]*${MONEY}`).exec(text)?.[1];
    out.balancePiasters = toPiasters(theirBalance);
  }

  if (out.amountPiasters === null) out.notes.push("amount");
  if (out.reference === null) out.notes.push("reference");
  if (out.messageAt === null) out.notes.push("message_at");
  if (out.balancePiasters === null) out.notes.push("balance");
  if (out.kind === "unknown") out.notes.push("no_wallet");
  if (out.kind === "outgoing") out.notes.push("not_an_incoming_transfer");

  out.status = out.kind === "unknown"
    ? "unparsed"
    : out.amountPiasters === null || out.reference === null
    ? "partial"
    : "parsed";
  return out;
}

/**
 * The English reader. Its anchors are the tokens that are stable across any
 * wording we have seen or expect - EGP, Ref, Available Balance, Received - and
 * everything around them is loose, so a message that is phrased a little
 * differently still reads instead of falling to the queue.
 */
function readEnglish(text: string, timeZone: string): ParsedTransfer {
  const out = base("english");
  const amount = new RegExp(`${CURRENCY}\\s*${MONEY}`).exec(text)?.[1];
  const sender = /from\s+([+0-9][0-9\s-]{6,20})/i.exec(text)?.[1];
  const ref = /Ref\s*:?\s*([0-9]{6,20})/i.exec(text)?.[1];
  const balance = new RegExp(`Available Balance\\s*:?\\s*${MONEY}`, "i").exec(text)?.[1];
  const received = /\bReceived\b/i.test(text);

  out.amountPiasters = toPiasters(amount);
  out.payerWallet = canonicalPhone(sender) ?? phonesIn(text)[0] ?? null;
  // "to Mobile Account Number 9865" is not the wallet: leave it null
  out.payeeWallet = null;
  out.reference = ref ?? null;
  out.balancePiasters = toPiasters(balance);
  out.messageAt = englishInstant(text, timeZone);
  // tolerant on purpose: the word Received may be phrased differently in the
  // template Ali's own wallet uses, so an amount, a reference and a sender
  // number are enough to call it money in
  out.kind =
    received || (out.amountPiasters !== null && out.reference !== null && out.payerWallet !== null)
      ? "incoming"
      : "unknown";

  if (out.amountPiasters === null) out.notes.push("amount");
  if (out.reference === null) out.notes.push("reference");
  if (out.messageAt === null) out.notes.push("message_at");
  if (out.balancePiasters === null) out.notes.push("balance");
  out.notes.push("payee_wallet_not_in_template");

  out.status = out.kind === "unknown"
    ? "unparsed"
    : out.amountPiasters === null || out.reference === null
    ? "partial"
    : "parsed";
  return out;
}

/**
 * Read one SMS. The template is detected first, then its own reader runs.
 * Anything else is unparsed with its raw text kept by the caller.
 */
export function parseVodafoneCashMessage(raw: string, timeZone = "Africa/Cairo"): ParsedTransfer {
  const text = normalise(raw ?? "");
  if (text === "") return { ...base("unknown"), notes: ["empty"] };

  const template = detectTemplate(text);
  if (template === "english") return readEnglish(text, timeZone);
  if (template === "arabic") return readArabic(text, timeZone);

  // Neither reader recognised it. It is still stored with its raw text and the
  // envelope's sender, time and ids, and whatever the stable tokens give up is
  // salvaged so the queue shows the reference a person needs to find the payment
  // by hand. The kind stays unknown on purpose: an unread message must never
  // auto-match an order on a guess.
  const out = base("unknown");
  out.notes.push("template_not_recognised");
  out.reference = /Ref\s*:?\s*([0-9]{6,20})/i.exec(text)?.[1] ?? null;
  out.amountPiasters = toPiasters(new RegExp(`${CURRENCY}\\s*${MONEY}`, "i").exec(text)?.[1]);
  out.balancePiasters = toPiasters(
    new RegExp(`(?:Available\\s+Balance|Balance)\\s*:?\\s*${MONEY}`, "i").exec(text)?.[1],
  );
  out.messageAt = englishInstant(text, timeZone) ??
    (() => {
      const m = /([0-9]{2}):([0-9]{2})\s+([0-9]{2})-([0-9]{2})-([0-9]{2})/.exec(text);
      return m ? cairoInstant(`20${m[3]}-${m[4]}-${m[5]}T${m[1]}:${m[2]}:00`, timeZone) : null;
    })();
  if (out.reference === null) out.notes.push("reference");
  return out;
}
