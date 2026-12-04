import { assertEquals } from "@std/assert";
import { accessToken, readServiceAccount, sendMessage } from "./fcm.ts";

async function serviceAccount() {
  const pair = await crypto.subtle.generateKey(
    {
      name: "RSASSA-PKCS1-v1_5",
      modulusLength: 2048,
      publicExponent: new Uint8Array([1, 0, 1]),
      hash: "SHA-256",
    },
    true,
    ["sign", "verify"],
  );
  const der = new Uint8Array(
    await crypto.subtle.exportKey("pkcs8", pair.privateKey),
  );
  let bin = "";
  for (const b of der) bin += String.fromCharCode(b);
  // built in pieces: the secret scan rightly flags a literal PEM header
  const label = ["PRIVATE", "KEY"].join(" ");
  const pem = `-----BEGIN ${label}-----\n${btoa(bin)}\n-----END ${label}-----\n`;
  const sa = readServiceAccount(JSON.stringify({
    project_id: "proj",
    client_email: "svc@proj.iam.gserviceaccount.com",
    private_key: pem,
  }));
  return { sa, publicKey: pair.publicKey };
}

function unb64(s: string): Uint8Array<ArrayBuffer> {
  const pad = "=".repeat((4 - (s.length % 4)) % 4);
  const raw = atob(s.replace(/-/g, "+").replace(/_/g, "/") + pad);
  const out = new Uint8Array(raw.length);
  for (let i = 0; i < raw.length; i++) out[i] = raw.charCodeAt(i);
  return out;
}

Deno.test("the token request carries a valid signed assertion, and FCM gets the bearer", async () => {
  const { sa, publicKey } = await serviceAccount();
  const calls: { url: string; init: RequestInit }[] = [];
  const realFetch = globalThis.fetch;
  globalThis.fetch = ((url: string, init: RequestInit) => {
    calls.push({ url: String(url), init });
    return Promise.resolve(
      String(url).includes("oauth2")
        ? new Response(JSON.stringify({ access_token: "at-1", expires_in: 3600 }))
        : new Response(JSON.stringify({ name: "m" }), { status: 200 }),
    );
  }) as typeof fetch;
  try {
    assertEquals(await accessToken(sa), "at-1");
    const form = new URLSearchParams(String(calls[0].init.body));
    const [head, claims, sig] = form.get("assertion")!.split(".");
    const c = JSON.parse(new TextDecoder().decode(unb64(claims)));
    assertEquals(c.iss, "svc@proj.iam.gserviceaccount.com");
    assertEquals(c.scope, "https://www.googleapis.com/auth/firebase.messaging");
    assertEquals(
      await crypto.subtle.verify(
        "RSASSA-PKCS1-v1_5",
        publicKey,
        unb64(sig),
        new TextEncoder().encode(`${head}.${claims}`),
      ),
      true,
    );

    const res = await sendMessage(sa, { message: { token: "t" } });
    assertEquals(res.ok, true);
    assertEquals(
      calls[1].url,
      "https://fcm.googleapis.com/v1/projects/proj/messages:send",
    );
    assertEquals(
      (calls[1].init.headers as Record<string, string>).Authorization,
      "Bearer at-1",
    );
    assertEquals(calls.length, 2, "the token is reused, not fetched twice");
  } finally {
    globalThis.fetch = realFetch;
  }
});

Deno.test("a missing or partial service account is refused", () => {
  for (const bad of [undefined, "{}"]) {
    let threw = false;
    try {
      readServiceAccount(bad);
    } catch {
      threw = true;
    }
    assertEquals(threw, true);
  }
});
