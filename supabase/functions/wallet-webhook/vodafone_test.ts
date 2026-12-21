import { assertEquals } from "@std/assert";
import {
  cairoInstant,
  canonicalPhone,
  detectTemplate,
  normalise,
  parseVodafoneCashMessage,
  toPiasters,
} from "./vodafone.ts";

// Ali's own Arabic message, forwarded 21 Dec 2026.
const INCOMING =
  `تم استلام مبلغ 5 جنيه من رقم 01010073990 المسجل بإسم Abdelrahman W Elgammal على رقم محفظتك  01025846123.
رصيدك الحالي: 5.07 جنيه
تاريخ العملية: 13:34 26-12-21
رقم العملية: 027097061332
تابع كل مصفوفاتك من تاريخ المعاملات على أبلكيشن أنا فودافون http://vf.eg/vfcash`;

// The sender's copy of the same transfer: same transaction number, THEIR balance.
const OUTGOING =
  `تم تحويل 5 جنيه لرقم 01025846123 مصاريف الخدمة 1 جنيه رصيد حسابك فى فودافون كاش الحالي 50.58.
تاريخ العملية 13:34 26-12-21 :
رقم العملية 027097061332 :
فودافون كاش خدمات متعدهاش، اعمل أي معاملة دفع بفودافون كاش وهتكسب موتوسيكل ,جنيه دهب أوهدايا تانية كتير! https://vf.eg/p?id=paymentspromo`;

// The English message Ali forwarded (26 May 2026). It is NOT from his wallet:
// account 9865, a May date and a 301.24 balance are none of his, and he has said
// so. It is evidence that a second template exists and a shape to read; the
// English template for his own wallet is unconfirmed until he forwards one.
const ENGLISH =
  "May 26, 2026 6:43:39 PM: Received EGP300 from 00201000911654 to Mobile Account Number 9865. Ref: 020340914991 Available Balance: 301.24";

Deno.test("the real Arabic message parses to every field", () => {
  const p = parseVodafoneCashMessage(INCOMING);
  assertEquals(p.template, "arabic");
  assertEquals(p.kind, "incoming");
  assertEquals(p.status, "parsed");
  assertEquals(p.amountPiasters, 500);
  assertEquals(p.payerWallet, "01010073990");
  assertEquals(p.payerName, "Abdelrahman W Elgammal");
  assertEquals(p.payeeWallet, "01025846123");
  assertEquals(p.balancePiasters, 507);
  assertEquals(p.reference, "027097061332");
  assertEquals(p.notes, []);
  assertEquals(p.messageAt, "2026-12-21T11:34:00.000Z");
});

Deno.test("the Arabic year is read first: 26-12-21 is December 2026", () => {
  const p = parseVodafoneCashMessage(INCOMING);
  assertEquals(new Date(p.messageAt!).getUTCFullYear(), 2026);
  assertEquals(new Date(p.messageAt!).getUTCMonth(), 11);
  assertEquals(new Date(p.messageAt!).getUTCDate(), 21);
});

Deno.test("the sender's own copy is recognised and never treated as a payment", () => {
  const p = parseVodafoneCashMessage(OUTGOING);
  assertEquals(p.kind, "outgoing");
  assertEquals(p.reference, "027097061332");
  assertEquals(p.balancePiasters, 5058);
  assertEquals(p.notes.includes("not_an_incoming_transfer"), true);
});

Deno.test("a decimal amount is piasters, not a rounded number", () => {
  const text = INCOMING.replace("مبلغ 5 جنيه", "مبلغ 127.25 جنيه").replace("5.07", "132.32");
  const p = parseVodafoneCashMessage(text);
  assertEquals(p.amountPiasters, 12725);
  assertEquals(p.balancePiasters, 13232);
  assertEquals(p.status, "parsed");
});

Deno.test("Arabic-Indic digits are read as digits", () => {
  const arabic = INCOMING
    .replace("01010073990", "٠١٠١٠٠٧٣٩٩٠")
    .replace("027097061332", "٠٢٧٠٩٧٠٦١٣٣٢")
    .replace("13:34", "١٣:٣٤");
  const p = parseVodafoneCashMessage(arabic);
  assertEquals(p.payerWallet, "01010073990");
  assertEquals(p.reference, "027097061332");
  assertEquals(p.status, "parsed");
  assertEquals(p.messageAt, "2026-12-21T11:34:00.000Z");
});

Deno.test("a message with no balance line is still a payment, and says what is missing", () => {
  const text = INCOMING.split("\n").filter((l) => !l.includes("رصيدك")).join("\n");
  const p = parseVodafoneCashMessage(text);
  assertEquals(p.status, "parsed");
  assertEquals(p.balancePiasters, null);
  assertEquals(p.notes.includes("balance"), true);
  assertEquals(p.amountPiasters, 500);
});

Deno.test("a message with a balance but no transaction number is partial", () => {
  const text = INCOMING.split("\n").filter((l) => !l.includes("رقم العملية")).join("\n");
  const p = parseVodafoneCashMessage(text);
  assertEquals(p.status, "partial");
  assertEquals(p.reference, null);
  assertEquals(p.notes.includes("reference"), true);
  assertEquals(p.balancePiasters, 507);
});

Deno.test("a message with no amount is partial and never guesses one", () => {
  const text = INCOMING.replace("مبلغ 5 جنيه", "مبلغ غير معروف جنيه");
  const p = parseVodafoneCashMessage(text);
  assertEquals(p.amountPiasters, null);
  assertEquals(p.status, "partial");
  assertEquals(p.notes.includes("amount"), true);
});

Deno.test("the real English message parses to every field it carries", () => {
  const p = parseVodafoneCashMessage(ENGLISH);
  assertEquals(p.template, "english");
  assertEquals(p.kind, "incoming");
  assertEquals(p.status, "parsed");
  assertEquals(p.amountPiasters, 30000);
  // 00201000911654 is the same payer as 01000911654
  assertEquals(p.payerWallet, "01000911654");
  assertEquals(p.reference, "020340914991");
  assertEquals(p.balancePiasters, 30124);
  // 26 May 2026, 18:43:39 in Cairo, which keeps summer time: UTC+03:00
  assertEquals(p.messageAt, "2026-05-26T15:43:39.000Z");
  // the template names an account number, not the wallet: null, never a guess
  assertEquals(p.payeeWallet, null);
  assertEquals(p.notes.includes("payee_wallet_not_in_template"), true);
});

Deno.test("an English amount with decimals is piasters", () => {
  const p = parseVodafoneCashMessage(ENGLISH.replace("EGP300", "EGP300.50"));
  assertEquals(p.amountPiasters, 30050);
});

Deno.test("an English sender without the international prefix is the same payer", () => {
  const prefixed = parseVodafoneCashMessage(ENGLISH);
  const plain = parseVodafoneCashMessage(ENGLISH.replace("00201000911654", "01000911654"));
  assertEquals(plain.payerWallet, prefixed.payerWallet);
});

Deno.test("an English message with no balance line is still a payment", () => {
  const p = parseVodafoneCashMessage(ENGLISH.replace("Available Balance: 301.24", ""));
  assertEquals(p.status, "parsed");
  assertEquals(p.balancePiasters, null);
  assertEquals(p.notes.includes("balance"), true);
});

Deno.test("an English message with no reference is partial, and never matched blind", () => {
  const p = parseVodafoneCashMessage(ENGLISH.replace("Ref: 020340914991", ""));
  assertEquals(p.status, "partial");
  assertEquals(p.reference, null);
  assertEquals(p.notes.includes("reference"), true);
});

Deno.test("something that is not a transfer is unparsed, not a guess", () => {
  assertEquals(parseVodafoneCashMessage("كود التحقق 1234").status, "unparsed");
  assertEquals(parseVodafoneCashMessage("").status, "unparsed");
  assertEquals(parseVodafoneCashMessage("تم استلام مبلغ").status, "unparsed");
  assertEquals(parseVodafoneCashMessage("تم استلام مبلغ").notes.includes("no_wallet"), true);
  // a third template we have never seen goes to the queue, not into a guess
  const unknown = parseVodafoneCashMessage("Your account was credited. Thank you.");
  assertEquals(unknown.status, "unparsed");
  assertEquals(unknown.template, "unknown");
  assertEquals(unknown.notes.includes("template_not_recognised"), true);
});

Deno.test("the template is detected from its own furniture", () => {
  assertEquals(detectTemplate(INCOMING), "arabic");
  assertEquals(detectTemplate(OUTGOING), "arabic");
  assertEquals(detectTemplate(ENGLISH), "english");
  assertEquals(detectTemplate("hello"), "unknown");
});

Deno.test("one canonical payer number, whichever template wrote it", () => {
  assertEquals(canonicalPhone("00201000911654"), "01000911654");
  assertEquals(canonicalPhone("+201000911654"), "01000911654");
  assertEquals(canonicalPhone("201000911654"), "01000911654");
  assertEquals(canonicalPhone("01000911654"), "01000911654");
  assertEquals(canonicalPhone("0100 091 1654"), "01000911654");
});

Deno.test("Cairo time follows the clock the country keeps, not a fixed offset", () => {
  assertEquals(cairoInstant("2026-12-21T13:34:00"), "2026-12-21T11:34:00.000Z");
  assertEquals(cairoInstant("2026-07-21T13:34:00"), "2026-07-21T10:34:00.000Z");
});

Deno.test("a slightly different English wording still reads", () => {
  // the tokens we anchor on, with the sentence around them rewritten
  const p = parseVodafoneCashMessage(
    "Received EGP300 from 00201000911654. Ref: 020340914991 Available Balance: 301.24 on 26 May 2026 6:43:39 PM",
  );
  assertEquals(p.template, "english");
  assertEquals(p.kind, "incoming");
  assertEquals(p.amountPiasters, 30000);
  assertEquals(p.reference, "020340914991");
  assertEquals(p.status, "parsed");
});

Deno.test("an unreadable message still carries its reference into the queue", () => {
  // no template token we recognise, but the reference is there: it is what lets
  // a person find the payment by hand
  const p = parseVodafoneCashMessage(
    "A transfer of EGP 300 reached your account. Ref: 020340914991. Have a nice day.",
  );
  assertEquals(p.template, "unknown");
  assertEquals(p.status, "unparsed");
  assertEquals(p.reference, "020340914991");
  assertEquals(p.amountPiasters, 30000);
  assertEquals(p.notes.includes("template_not_recognised"), true);
  // and it must not be matchable on a guess
  assertEquals(p.kind, "unknown");
});

Deno.test("digits and spacing are normalised before anything is matched", () => {
  assertEquals(normalise("  5.07   جنيه "), "5.07 جنيه");
  assertEquals(normalise("٠٢٧٠٩٧٠٦١٣٣٢"), "027097061332");
  assertEquals(toPiasters("5"), 500);
  assertEquals(toPiasters("5.7"), 570);
  assertEquals(toPiasters("5.07"), 507);
  assertEquals(toPiasters("nope"), null);
});
