import { assertEquals } from "@std/assert";
import { sign, signatureProblem } from "./signature.ts";

const SECRET = "the-signing-key-from-the-app";
const BODY = '{"deviceId":"dev","event":"sms:received","payload":{"message":"hi"}}';
const NOW = 1766320000;

Deno.test("a correctly signed request is accepted", async () => {
  const ts = String(NOW - 5);
  const signature = await sign(SECRET, BODY, ts);
  assertEquals(await signatureProblem(SECRET, BODY, { signature, timestamp: ts }, NOW), null);
});

Deno.test("an unsigned request is refused", async () => {
  assertEquals(
    await signatureProblem(SECRET, BODY, { signature: null, timestamp: String(NOW) }, NOW),
    "unsigned",
  );
  assertEquals(
    await signatureProblem(SECRET, BODY, { signature: "abc", timestamp: null }, NOW),
    "no_timestamp",
  );
});

Deno.test("a body changed after signing is refused", async () => {
  const ts = String(NOW);
  const signature = await sign(SECRET, BODY, ts);
  const tampered = BODY.replace('"hi"', '"hi there"');
  assertEquals(
    await signatureProblem(SECRET, tampered, { signature, timestamp: ts }, NOW),
    "bad_signature",
  );
});

Deno.test("a stale timestamp is refused, even with a signature that matches it", async () => {
  const ts = String(NOW - 3600);
  const signature = await sign(SECRET, BODY, ts);
  assertEquals(
    await signatureProblem(SECRET, BODY, { signature, timestamp: ts }, NOW),
    "stale",
  );
});

Deno.test("a different key is refused", async () => {
  const ts = String(NOW);
  const signature = await sign("another-key", BODY, ts);
  assertEquals(
    await signatureProblem(SECRET, BODY, { signature, timestamp: ts }, NOW),
    "bad_signature",
  );
});

Deno.test("no signing key configured refuses everything", async () => {
  const ts = String(NOW);
  const signature = await sign(SECRET, BODY, ts);
  assertEquals(
    await signatureProblem("", BODY, { signature, timestamp: ts }, NOW),
    "no_signing_key",
  );
});
