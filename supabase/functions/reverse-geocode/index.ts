// reverse-geocode is served from here; the logic lives in geocode.ts so a test
// can import it without starting a server (which is why the other functions
// split the same way).
import { handle } from "./geocode.ts";

Deno.serve(handle);
