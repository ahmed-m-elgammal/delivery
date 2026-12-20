// reverse-geocode is served from here; the logic lives in geocode.ts so a test
// can import it without starting a server (which is why the other functions
// split the same way).
//
// The same function also serves /maps-link (mapsLink.ts): a pasted Google Maps
// link in, the pin it carries out. It rides here because the dashboards already
// have this door and the workflow that deploys it, and because a second function
// would be a second deployment lane for one endpoint. The two paths share
// nothing but the host.
import { handle } from "./geocode.ts";
import { handleMapsLink } from "./mapsLink.ts";

Deno.serve((req) =>
  new URL(req.url).pathname.endsWith("/maps-link") ? handleMapsLink(req) : handle(req)
);
