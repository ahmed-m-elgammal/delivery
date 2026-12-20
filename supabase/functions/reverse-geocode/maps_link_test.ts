// maps-link: what a pasted Google Maps link carries, tested against the links
// Ali actually sent.
//
// The four resolved addresses are what his short links 302 to, captured by
// following them. Two carry a plus code, two carry a name and an id and no pin
// at all, and the difference is the whole point: a place page with no pin must
// be refused, not turned into a guess.
import { assert, assertEquals, assertMatch } from "@std/assert";
import {
  decodePlusCode,
  distanceKm,
  encodePoint,
  handleMapsLink,
  originAllowed,
  type Point,
  pointFromMapsUrl,
  resolveLink,
} from "./mapsLink.ts";

const ARISH: Point = { lat: 31.13, lon: 33.8 };

const ROKNA =
  "https://www.google.com/maps/place/Rokna+Restaurant+and+Cafe/data=!4m2!3m1!1s0x14fc2b00297003a7:0x44ba3bde6c9f96cb!18m1!1e1";
const CREPE =
  "https://www.google.com/maps/place/Crepe+Corner,+Qesm+Thaleth+Al+Arish,+North+Sinai+Governorate+8953632/data=!4m2!3m1!1s0x14fc2bdb520be987:0x8764e1df051989ac!18m1!1e1";
const PIZZA =
  "https://www.google.com/maps/place/4PC9%2BH84+Pizza+Roma+%7C+%D8%A7%D9%84%D8%B9%D8%B1%D9%8A%D8%B4%D8%8C+Third+Al+Areesh/data=!4m2!3m1!1s0x14fc2b17d398bead:0xbc794";
const TEBY =
  "https://www.google.com/maps/place/4PCC%2BRC6+%D9%85%D8%B7%D8%B9%D9%85+%D8%AA%D8%B1%D9%88%D9%8A%D9%82%D8%A9,+Shokry+Al+Kotaly+St,+Third+Al+Areesh/data=!4m2!3m1!1s0x14fc2b007a746dcb:0x398d8fff2cb8817";

/** A fetch that answers one redirect and nothing else. */
function redirectingTo(target: string): typeof fetch {
  return (() =>
    Promise.resolve(
      new Response(null, { status: 302, headers: { location: target } }),
    )) as unknown as typeof fetch;
}

Deno.test("a place link with only a name and an id carries no pin", () => {
  assertEquals(pointFromMapsUrl(ROKNA, ARISH), "no_pin");
  assertEquals(pointFromMapsUrl(CREPE, ARISH), "no_pin");
});

Deno.test("a plus code in the link is decoded, and lands where the shop is", () => {
  const pizza = pointFromMapsUrl(PIZZA, ARISH);
  assert(typeof pizza === "object");
  if (typeof pizza !== "object") return;
  assertEquals(pizza.approximate, true);
  // the pin we already hold for Pizza Corner is 31.1213791, 33.7183281
  assert(distanceKm(pizza.point, { lat: 31.1213791, lon: 33.7183281 }) * 1000 < 15);

  const teby = pointFromMapsUrl(TEBY, ARISH);
  assert(typeof teby === "object");
  if (typeof teby !== "object") return;
  // a cell, not the door: about 77 m from the pin we hold, which is why the
  // screen says approximate and keeps the numbers
  const off = distanceKm(teby.point, { lat: 31.1214033, lon: 33.7214086 }) * 1000;
  assert(off > 50 && off < 120, `expected the known cell offset, got ${Math.round(off)} m`);
});

Deno.test("a short plus code with nothing to pair it with is refused", () => {
  assertEquals(pointFromMapsUrl(PIZZA, null), "needs_reference");
});

Deno.test("the pin wins over the camera, and the camera is not a pin in a place link", () => {
  const pin = pointFromMapsUrl(
    "https://www.google.com/maps/place/x/data=!4m2!3m1!8m2!3d31.1214033!4d33.7214086",
    null,
  );
  assert(typeof pin === "object");
  if (typeof pin === "object") {
    assertEquals(pin.point, { lat: 31.1214033, lon: 33.7214086 });
    assertEquals(pin.approximate, false);
  }
  // a place link whose @ is a default viewport: no pin, and never the viewport
  assertEquals(
    pointFromMapsUrl("https://www.google.com/maps/place/Rokna/@45.8333507,-119.6982272,4z", null),
    "no_pin",
  );
  // a dropped pin is exactly this shape
  const dropped = pointFromMapsUrl("https://www.google.com/maps/@31.1219107,33.7188376,17z", null);
  assert(typeof dropped === "object");
  if (typeof dropped === "object") {
    assertEquals(dropped.point, { lat: 31.1219107, lon: 33.7188376 });
  }
});

Deno.test("a search or a list carries no pin", () => {
  assertEquals(pointFromMapsUrl("https://www.google.com/maps/search/pizza+arish", null), "no_pin");
});

Deno.test("the hop follows a short link to the address it points at", async () => {
  const pizza = await resolveLink(
    "https://maps.app.goo.gl/TbgjTVbmj8dki1DB8",
    ARISH,
    redirectingTo(PIZZA),
  );
  assert(typeof pizza === "object");
  if (typeof pizza === "object") assertEquals(pizza.approximate, true);

  const rokna = await resolveLink(
    "https://maps.app.goo.gl/A8JKNd9MpxB41Fbz6",
    ARISH,
    redirectingTo(ROKNA),
  );
  assertEquals(rokna, "no_pin");
});

Deno.test("a link that does not point at Google Maps is refused before any request", async () => {
  let asked = 0;
  const counting = (() => {
    asked += 1;
    return Promise.resolve(new Response(null, { status: 200 }));
  }) as unknown as typeof fetch;
  assertEquals(await resolveLink("https://example.com/maps", null, counting), "not_a_maps_link");
  assertEquals(asked, 0);
});

Deno.test("a plus code decodes to the same place the spec example names", () => {
  const zurich = decodePlusCode("8FVC9G8F+6W", null);
  assert(zurich);
  if (zurich) {
    assert(Math.abs(zurich.lat - 47.3655) < 0.001);
    assert(Math.abs(zurich.lon - 8.52475) < 0.001);
  }
});

Deno.test("a point encodes to a code that decodes back to it", () => {
  const code = encodePoint({ lat: 31.1219107, lon: 33.7188376 }, 11);
  const back = decodePlusCode(`${code.slice(0, 8)}+${code.slice(8)}`, null);
  assert(back);
  if (back) assert(distanceKm(back, { lat: 31.1219107, lon: 33.7188376 }) < 0.02);
});

Deno.test("the two dashboards may call this, and nothing else may", () => {
  assert(originAllowed("https://marketak-dashboard.pages.dev"));
  assert(originAllowed("https://marketak-dashboard-prod.pages.dev"));
  assert(originAllowed("https://admin-branch-maps-link.marketak-dashboard.pages.dev"));
  assert(!originAllowed("https://example.com"));
  assert(!originAllowed("https://marketak-dashboard.pages.dev.evil.test"));
  assert(!originAllowed(null));
});

Deno.test("the door answers a refusal as a refusal, and a GET not at all", async () => {
  const post = (body: unknown) =>
    new Request("https://fn.test/reverse-geocode/maps-link", {
      method: "POST",
      headers: {
        origin: "https://marketak-dashboard.pages.dev",
        "content-type": "application/json",
      },
      body: JSON.stringify(body),
    });

  const ok = await handleMapsLink(post({ link: PIZZA, near: ARISH }), redirectingTo(PIZZA));
  assertEquals(ok.status, 200);
  assertEquals(
    ok.headers.get("access-control-allow-origin"),
    "https://marketak-dashboard.pages.dev",
  );
  const answer = await ok.json();
  assertEquals(answer.approximate, true);

  const refused = await handleMapsLink(post({ link: ROKNA, near: ARISH }), redirectingTo(ROKNA));
  assertEquals(refused.status, 422);
  assertMatch(JSON.stringify(await refused.json()), /no_pin/);

  // the browser asks first, and a preflight that answers 500 fails the call
  const preflight = await handleMapsLink(
    new Request("https://fn.test/reverse-geocode/maps-link", {
      method: "OPTIONS",
      headers: {
        origin: "https://marketak-dashboard.pages.dev",
        "access-control-request-method": "POST",
        "access-control-request-headers": "authorization,apikey,content-type",
      },
    }),
  );
  assertEquals(preflight.status, 204);
  assertEquals(
    preflight.headers.get("access-control-allow-origin"),
    "https://marketak-dashboard.pages.dev",
  );
  assertMatch(preflight.headers.get("access-control-allow-headers") ?? "", /apikey/);

  const get = new Request("https://fn.test/reverse-geocode/maps-link", { method: "GET" });
  assertEquals((await handleMapsLink(get)).status, 405);

  const empty = await handleMapsLink(post({}), redirectingTo(PIZZA));
  assertEquals(empty.status, 400);

  const foreign = await handleMapsLink(
    new Request("https://fn.test/reverse-geocode/maps-link", {
      method: "POST",
      headers: { origin: "https://example.com", "content-type": "application/json" },
      body: JSON.stringify({ link: PIZZA, near: ARISH }),
    }),
    redirectingTo(PIZZA),
  );
  assertEquals(foreign.status, 200);
  assertEquals(foreign.headers.get("access-control-allow-origin"), null);
});
