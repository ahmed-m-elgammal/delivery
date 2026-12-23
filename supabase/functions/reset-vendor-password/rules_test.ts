import { assertEquals } from "@std/assert";
import { bearerToken, passwordProblem } from "./rules.ts";

Deno.test("the token is read out of the Authorization header, and nothing else is", () => {
  const withToken = new Request("https://example.test", {
    headers: { Authorization: "Bearer abc.def.ghi" },
  });
  assertEquals(bearerToken(withToken), "abc.def.ghi");

  const spaced = new Request("https://example.test", {
    headers: { Authorization: "  bearer   abc  " },
  });
  assertEquals(bearerToken(spaced), "abc");

  const none = new Request("https://example.test");
  assertEquals(bearerToken(none), null);
  const other = new Request("https://example.test", { headers: { Authorization: "Basic abc" } });
  assertEquals(bearerToken(other), null);
});

Deno.test("the generated shape is accepted: twelve to seventy-two, letters and digits, no spaces", () => {
  assertEquals(passwordProblem("Kx7mQp2rTv9w"), false);
  assertEquals(passwordProblem("Kx7mQp2rTv9wZd4n"), false);
  assertEquals(passwordProblem("a1".repeat(36)), false);
});

Deno.test("anything a person could not read out is refused", () => {
  // too short, and too long
  assertEquals(passwordProblem("Kx7mQp2rTv9"), true);
  assertEquals(passwordProblem(`${"a1".repeat(36)}x`), true);
  // no digit, and no letter
  assertEquals(passwordProblem("abcdefghijklmn"), true);
  assertEquals(passwordProblem("1234567890123456"), true);
  // a space is the character that gets lost first
  assertEquals(passwordProblem("Kx7m Qp2rTv9w"), true);
  assertEquals(passwordProblem(""), true);
});
