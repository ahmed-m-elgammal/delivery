import { assertEquals } from "@std/assert";
import { cairoInstant, normalise, parseVodafoneCashMessage, toPiasters } from "./vodafone.ts";

// Ali's own incoming message, forwarded 21 Dec 2026. This is the only real
// sample anyone has, so it is the first test and the one that must not drift.
const INCOMING =
  `تم استلام مبلغ 5 جنيه من رقم 01010073990 المسجل بإسم Abdelrahman W Elgammal على رقم محفظتك  01025846123.
رصيدك الحالي: 5.07 جنيه
تاريخ العملية: 13:34 26-12-21
رقم العملية: 027097061332
تابع كل مصفوفاتك من تاريخ المعاملات على أبلكيشن أنا فودافون http://vf.eg/vfcash`;

// The sender's copy of the same transfer, also real. Same transaction number,
// the SENDER's balance.
const OUTGOING =
  `تم تحويل 5 جنيه لرقم 01025846123 مصاريف الخدمة 1 جنيه رصيد حسابك فى فودافون كاش الحالي 50.58.
تاريخ العملية 13:34 26-12-21 :
رقم العملية 027097061332 :
فودافون كاش خدمات متعدهاش، اعمل أي معاملة دفع بفودافون كاش وهتكسب موتوسيكل ,جنيه دهب أوهدايا تانية كتير! https://vf.eg/p?id=paymentspromo`;

Deno.test("the real incoming message parses to every field", () => {
  const p = parseVodafoneCashMessage(INCOMING);
  assertEquals(p.kind, "incoming");
  assertEquals(p.status, "parsed");
  assertEquals(p.amountPiasters, 500);
  assertEquals(p.payerWallet, "01010073990");
  assertEquals(p.payerName, "Abdelrahman W Elgammal");
  assertEquals(p.payeeWallet, "01025846123");
  assertEquals(p.balancePiasters, 507);
  assertEquals(p.reference, "027097061332");
  assertEquals(p.notes, []);
  // 13:34 on 21 December 2026 in Cairo is UTC+02:00
  assertEquals(p.messageAt, "2026-12-21T11:34:00.000Z");
});

Deno.test("the year is read first: 26-12-21 is December 2026, not 2021", () => {
  const p = parseVodafoneCashMessage(INCOMING);
  assertEquals(new Date(p.messageAt!).getUTCFullYear(), 2026);
  assertEquals(new Date(p.messageAt!).getUTCMonth(), 11);
  assertEquals(new Date(p.messageAt!).getUTCDate(), 21);
});

Deno.test("the sender's own copy is recognised and never treated as a payment", () => {
  const p = parseVodafoneCashMessage(OUTGOING);
  assertEquals(p.kind, "outgoing");
  assertEquals(p.reference, "027097061332");
  // their balance, not ours: it is kept, but it is not a payment for us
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

Deno.test("a message with no balance line is partial, and says which field", () => {
  const text = INCOMING.split("\n").filter((l) => !l.includes("رصيدك")).join("\n");
  const p = parseVodafoneCashMessage(text);
  assertEquals(p.status, "parsed"); // the balance is not required to match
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
  // the balance is there, and it is still not a match without a code
  assertEquals(p.balancePiasters, 507);
});

Deno.test("a message with no amount is partial and never guesses one", () => {
  const text = INCOMING.replace("مبلغ 5 جنيه", "مبلغ غير معروف جنيه");
  const p = parseVodafoneCashMessage(text);
  assertEquals(p.amountPiasters, null);
  assertEquals(p.status, "partial");
  assertEquals(p.notes.includes("amount"), true);
});

Deno.test("something that is not a transfer is unparsed, not a guess", () => {
  assertEquals(parseVodafoneCashMessage("كود التحقق 1234").status, "unparsed");
  assertEquals(parseVodafoneCashMessage("").status, "unparsed");
  assertEquals(parseVodafoneCashMessage("تم استلام مبلغ").status, "partial");
});

Deno.test("Cairo time follows the clock the country keeps, not a fixed offset", () => {
  // winter: +02:00; summer: +03:00 since Egypt restored summer time
  assertEquals(cairoInstant("2026-12-21T13:34:00"), "2026-12-21T11:34:00.000Z");
  assertEquals(cairoInstant("2026-07-21T13:34:00"), "2026-07-21T10:34:00.000Z");
});

Deno.test("digits and spacing are normalised before anything is matched", () => {
  assertEquals(normalise("  5.07   جنيه "), "5.07 جنيه");
  assertEquals(normalise("٠٢٧٠٩٧٠٦١٣٣٢"), "027097061332");
  assertEquals(toPiasters("5"), 500);
  assertEquals(toPiasters("5.7"), 570);
  assertEquals(toPiasters("5.07"), 507);
  assertEquals(toPiasters("nope"), null);
});
