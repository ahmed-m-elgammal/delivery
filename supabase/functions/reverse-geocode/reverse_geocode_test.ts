import { assert, assertEquals } from "@std/assert";
import { EMPTY, geocode, languageFrom, placeFrom, pointFrom } from "./geocode.ts";

const at = (q: string) => new URL(`https://project.supabase.co/functions/v1/reverse-geocode?${q}`);

Deno.test("a real point passes, and a missing parameter is not zero", () => {
  assertEquals(pointFrom(at("lat=31.1316&lon=33.7984")), { lat: 31.1316, lon: 33.7984 });
  assertEquals(pointFrom(at("lat=0&lon=0")), null);
  assertEquals(pointFrom(at("lon=33.7984")), null);
  assertEquals(pointFrom(at("lat=31.1316")), null);
  assertEquals(pointFrom(at("lat=&lon=33.7984")), null);
  assertEquals(pointFrom(at("lat=91&lon=33.7984")), null);
});

Deno.test("two languages, anything else is English", () => {
  assertEquals(languageFrom(at("lang=ar")), "ar");
  assertEquals(languageFrom(at("lang=en")), "en");
  assertEquals(languageFrom(at("lang=fr")), "en");
  assertEquals(languageFrom(at("")), "en");
});

Deno.test("only the four fields cross the boundary", () => {
  const place = placeFrom({
    road: "Al Saha Street",
    houseNumber: null,
    area: "   ",
    city: "El Arish",
    provider: "nominatim",
    cached: true,
  });
  assertEquals(place, {
    road: "Al Saha Street",
    houseNumber: null,
    area: null,
    city: "El Arish",
  });
  assertEquals(placeFrom(null), EMPTY);
  assertEquals(placeFrom("nonsense"), EMPTY);
  assertEquals(placeFrom({ road: 7 }), EMPTY);
});

Deno.test("the worker is asked at the point, in the language, with the key", async () => {
  const seen: { url?: URL; headers?: Headers } = {};
  const result = await geocode({ lat: 31.1316, lon: 33.7984 }, "ar", {
    url: "https://marketak-geocode.example/",
    key: "s3cret",
    timeout: 1000,
    fetch: (input: RequestInfo | URL, init?: RequestInit) => {
      seen.url = new URL(String(input));
      seen.headers = new Headers(init?.headers);
      return Promise.resolve(
        Response.json({ road: "شارع الساحه", city: "Arish", provider: "nominatim" }),
      );
    },
  });
  assert(result.ok);
  assertEquals(result.place, { road: "شارع الساحه", houseNumber: null, area: null, city: "Arish" });
  assertEquals(seen.url?.origin ?? "", "https://marketak-geocode.example");
  assertEquals(seen.url?.searchParams.get("lat") ?? "", "31.1316");
  assertEquals(seen.url?.searchParams.get("lon") ?? "", "33.7984");
  assertEquals(seen.url?.searchParams.get("lang") ?? "", "ar");
  assertEquals(seen.headers?.get("x-geocode-key") ?? "", "s3cret");
});

Deno.test("no worker configured is a 503, not a guess", async () => {
  const result = await geocode({ lat: 31, lon: 33 }, "en", {
    url: "",
    key: "",
    timeout: 1000,
    fetch,
  });
  assertEquals(result, { ok: false, status: 503, error: "geocoder_not_configured" });
});

Deno.test("a worker that answers badly is reported with its own status", async () => {
  const result = await geocode({ lat: 31, lon: 33 }, "en", {
    url: "https://w.example/",
    key: "",
    timeout: 1000,
    fetch: () => Promise.resolve(new Response("nope", { status: 500 })),
  });
  assertEquals(result, { ok: false, status: 502, error: "upstream_failed", workerStatus: 500 });
});

Deno.test("a worker that is not there is a result, not an exception", async () => {
  const result = await geocode({ lat: 31, lon: 33 }, "en", {
    url: "https://w.example/",
    key: "",
    timeout: 1000,
    fetch: () => Promise.reject(new Error("dns")),
  });
  assert(!result.ok);
  assertEquals(result.status, 502);
});
