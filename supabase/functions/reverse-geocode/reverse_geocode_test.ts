import { assert, assertEquals } from "@std/assert";
import type { WorkerConfig } from "./geocode.ts";
import { EMPTY, geocode, handleWith, placeFrom, pointFrom } from "./geocode.ts";

const at = (body: unknown) => body;

/** A worker that answers a street, and remembers what it was asked. */
function worker(
  overrides: Partial<WorkerConfig> = {},
): { cfg: WorkerConfig; asked: { url?: URL; headers?: Headers }[] } {
  const asked: { url?: URL; headers?: Headers }[] = [];
  const cfg: WorkerConfig = {
    url: "https://marketak-geocode.example/",
    key: "s3cret",
    timeout: 1000,
    fetch: (input: RequestInfo | URL, init?: RequestInit) => {
      asked.push({ url: new URL(String(input)), headers: new Headers(init?.headers) });
      return Promise.resolve(
        Response.json({ road: "شارع الساحه", city: "Arish", provider: "nominatim" }),
      );
    },
    ...overrides,
  };
  return { cfg, asked };
}

const post = (body: unknown) =>
  new Request("https://functions.example/reverse-geocode", {
    method: "POST",
    body: JSON.stringify(body),
    headers: { "content-type": "application/json" },
  });

Deno.test("a real point passes, and a missing parameter is not zero", () => {
  assertEquals(pointFrom(at({ lat: 31.1316, lon: 33.7984 })), { lat: 31.1316, lon: 33.7984 });
  assertEquals(pointFrom(at({ lat: 0, lon: 0 })), null);
  assertEquals(pointFrom(at({ lon: 33.7984 })), null);
  assertEquals(pointFrom(at({ lat: 31.1316 })), null);
  assertEquals(pointFrom(at({ lat: "", lon: 33.7984 })), null);
  assertEquals(pointFrom(at({ lat: 91, lon: 33.7984 })), null);
});

Deno.test("only the four fields cross the boundary", () => {
  const place = placeFrom({
    road: "شارع الساحه",
    houseNumber: null,
    area: "   ",
    city: "El Arish",
    provider: "nominatim",
    cached: true,
  });
  assertEquals(place, {
    road: "شارع الساحه",
    houseNumber: null,
    area: null,
    city: "El Arish",
  });
  assertEquals(placeFrom(null), EMPTY);
  assertEquals(placeFrom("nonsense"), EMPTY);
  assertEquals(placeFrom({ road: 7 }), EMPTY);
});

Deno.test("the worker is asked at the point, with the key, and no language", async () => {
  const { cfg, asked } = worker();
  const result = await geocode({ lat: 31.1316, lon: 33.7984 }, cfg);

  assert(result.ok);
  assertEquals(result.place, {
    road: "شارع الساحه",
    houseNumber: null,
    area: null,
    city: "Arish",
  });
  assertEquals(asked[0].url?.origin ?? "", "https://marketak-geocode.example");
  assertEquals(asked[0].url?.searchParams.get("lat") ?? "", "31.1316");
  assertEquals(asked[0].url?.searchParams.get("lon") ?? "", "33.7984");
  assertEquals(asked[0].url?.searchParams.get("lang"), null);
  assertEquals(asked[0].headers?.get("x-geocode-key") ?? "", "s3cret");
});

Deno.test("no worker configured is a 503, not a guess", async () => {
  const result = await geocode({ lat: 31, lon: 33 }, {
    url: "",
    key: "",
    timeout: 1000,
    fetch,
  });
  assertEquals(result, { ok: false, status: 503, error: "geocoder_not_configured" });
});

Deno.test("a worker that answers badly is reported with its own status", async () => {
  const result = await geocode({ lat: 31, lon: 33 }, {
    url: "https://w.example/",
    key: "",
    timeout: 1000,
    fetch: () => Promise.resolve(new Response("nope", { status: 500 })),
  });
  assertEquals(result, { ok: false, status: 502, error: "upstream_failed", workerStatus: 500 });
});

Deno.test("a worker that is not there is a result, not an exception", async () => {
  const result = await geocode({ lat: 31, lon: 33 }, {
    url: "https://w.example/",
    key: "",
    timeout: 1000,
    fetch: () => Promise.reject(new Error("dns")),
  });
  assert(!result.ok);
  assertEquals(result.status, 502);
});

Deno.test("a GET is refused, and the worker is never called", async () => {
  // The app used to send a GET with query parameters while this function
  // answered POST only: every call failed, and the client turned the 405 into
  // "nothing here". The gate is the thing that has to be pinned.
  const { cfg, asked } = worker();
  const response = await handleWith(
    new Request("https://functions.example/reverse-geocode?lat=31.1316&lon=33.7984"),
    cfg,
  );
  assertEquals(response.status, 405);
  assertEquals(await response.json(), { error: "method_not_allowed" });
  assertEquals(asked.length, 0);
});

Deno.test("a POST with no JSON body is a 400, and asks nobody", async () => {
  const { cfg, asked } = worker();
  const response = await handleWith(
    new Request("https://functions.example/reverse-geocode", { method: "POST", body: "not json" }),
    cfg,
  );
  assertEquals(response.status, 400);
  assertEquals(await response.json(), { error: "invalid_body" });
  assertEquals(asked.length, 0);
});

Deno.test("a POST with half a point is refused, not sent as zero", async () => {
  const { cfg, asked } = worker();
  const response = await handleWith(post({ lon: 33.7984 }), cfg);
  assertEquals(response.status, 400);
  assertEquals(await response.json(), { error: "invalid_point" });
  assertEquals(asked.length, 0);
});

Deno.test("a POST with a point answers the four fields", async () => {
  const { cfg, asked } = worker();
  const response = await handleWith(post({ lat: 31.1316, lon: 33.7984 }), cfg);

  assertEquals(response.status, 200);
  assertEquals(await response.json(), {
    road: "شارع الساحه",
    houseNumber: null,
    area: null,
    city: "Arish",
  });
  assertEquals(asked.length, 1);
  assertEquals(asked[0].url?.searchParams.get("lat") ?? "", "31.1316");
});

Deno.test("an unconfigured worker is a 503 with its own reason", async () => {
  const { cfg } = worker({ url: "" });
  const response = await handleWith(post({ lat: 31.1316, lon: 33.7984 }), cfg);
  assertEquals(response.status, 503);
  assertEquals(await response.json(), {
    error: "geocoder_not_configured",
    worker: null,
  });
});
