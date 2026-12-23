import { assertEquals } from "@std/assert";
import {
  addressFor,
  bearerToken,
  INTERNAL_DOMAIN,
  localPart,
  looksLikeEmail,
  passwordProblem,
} from "./rules.ts";

Deno.test("the English name becomes the address: lowercase, spaces and punctuation to underscores", () => {
  assertEquals(localPart("Pizza Corner", "pizza-corner"), "pizza_corner");
  assertEquals(localPart("  El-Nour   Supermarket ", "x"), "el_nour_supermarket");
  assertEquals(localPart("Abu Tarek's Grill", "x"), "abu_tarek_s_grill");
  assertEquals(localPart("Café Noir", "x"), "cafe_noir");
  assertEquals(localPart("7 Stars", "x"), "7_stars");
});

Deno.test("a name that leaves nothing behind falls back to the slug, then to vendor", () => {
  // a name typed in Arabic is not an address on this domain
  assertEquals(localPart("بيتزا كورنر", "pizza-corner"), "pizza_corner");
  assertEquals(localPart("!!!", "el-nour"), "el_nour");
  assertEquals(localPart("", ""), "vendor");
  assertEquals(localPart("a", "b"), "vendor");
});

Deno.test("the local part never outgrows the address", () => {
  const long = localPart("x".repeat(120), "slug");
  assertEquals(long.length, 64);
});

Deno.test("a taken address gets a number, and the number keeps the address legal", () => {
  assertEquals(addressFor("pizza_corner", 0), "pizza_corner@marketak.internal");
  assertEquals(addressFor("pizza_corner", 1), "pizza_corner_2@marketak.internal");
  assertEquals(addressFor("pizza_corner", 9), "pizza_corner_10@marketak.internal");
  const long = addressFor("x".repeat(64), 9);
  assertEquals(long.length <= 64 + 1 + INTERNAL_DOMAIN.length, true);
  assertEquals(long.endsWith("_10@marketak.internal"), true);
});

Deno.test("the domain is the reserved one, and it is the only one this function makes", () => {
  assertEquals(INTERNAL_DOMAIN, "marketak.internal");
  assertEquals(addressFor("a", 0).endsWith(`@${INTERNAL_DOMAIN}`), true);
});

Deno.test("a password needs letters and digits, no spaces, and a readable length", () => {
  assertEquals(passwordProblem("Kx7mQp2rTv9wZd4n"), false);
  assertEquals(passwordProblem("short"), true);
  assertEquals(passwordProblem("x".repeat(73)), true);
  // letters alone or digits alone are refused: the dashboard generates both
  assertEquals(passwordProblem("abcdefghijklmnop"), true);
  assertEquals(passwordProblem("1234567890123456"), true);
  // a space is the character that gets lost when a password is read out loud
  assertEquals(passwordProblem("Kx7m Qp2rTv9wZd"), true);
  assertEquals(passwordProblem("Kx7mQp2rTv9wZd4n"), false);
});

Deno.test("an address is something at something with a dot, and any domain will do", () => {
  assertEquals(looksLikeEmail("owner@shop.eg"), true);
  assertEquals(looksLikeEmail(" owner@shop.eg "), true);
  assertEquals(looksLikeEmail("owner@shop"), false);
  assertEquals(looksLikeEmail(""), false);
});

Deno.test("the session arrives in the Authorization header, or it does not arrive", () => {
  const withToken = new Request("https://x.test/", { headers: { Authorization: "Bearer abc" } });
  assertEquals(bearerToken(withToken), "abc");
  assertEquals(bearerToken(new Request("https://x.test/")), null);
});
