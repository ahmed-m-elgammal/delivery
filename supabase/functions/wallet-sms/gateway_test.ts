import { assertEquals } from "@std/assert";
import { egp, gatewayId, sendRequest, simSlot, smsText } from "./gateway.ts";

Deno.test("the message names the amount and the order, and nothing else", () => {
  const text = smsText({ order_code: "MK-7F3A2", amount_piasters: 500 });
  assertEquals(text.includes("MK-7F3A2"), true);
  assertEquals(text.includes("5 جنيه"), true);
  // the sentence is the whole message: no fee, no shop, no link
  assertEquals(text.includes("{"), false);
});

Deno.test("money reads the way the customer saw it", () => {
  assertEquals(egp(500), "5");
  assertEquals(egp(507), "5.07");
  assertEquals(egp(12725), "127.25");
  assertEquals(egp(null), "0");
});

Deno.test("the request carries our own id, the phone and the text", () => {
  const row = {
    id: "9d2f0c1e-0000-4000-8000-000000000001",
    phone: "+20 101 234 5678",
    order_code: "MK-7F3A2",
    amount_piasters: 500,
    attempts: 0,
    sim_number: 2,
    send_attempt: 1,
  };
  const request = sendRequest(row);
  assertEquals(request.phone, "+201012345678");
  assertEquals(request.id, gatewayId(row.id));
  assertEquals(request.text.includes("MK-7F3A2"), true);
});

Deno.test("the send names the SIM the money arrived on, and never omits it", () => {
  const base = {
    id: "9d2f0c1e-0000-4000-8000-000000000001",
    phone: "01012345678",
    order_code: "MK-7F3A2",
    amount_piasters: 500,
    attempts: 0,
    send_attempt: 1,
  };
  // the app refuses a send with no simNumber, so the field is always present
  assertEquals(sendRequest({ ...base, sim_number: 2 }).simNumber, 2);
  assertEquals(sendRequest({ ...base, sim_number: 1 }).simNumber, 1);
  assertEquals(sendRequest({ ...base, sim_number: null }).simNumber, 1);
  assertEquals(sendRequest({ ...base, sim_number: 0 }).simNumber, 1);
  assertEquals(simSlot(null), 1);
});

Deno.test("the gateway id is stable for one row and one attempt", () => {
  const id = "9d2f0c1e-0000-4000-8000-000000000001";
  assertEquals(gatewayId(id), gatewayId(id));
  assertEquals(gatewayId(id, 1), gatewayId(id));
  assertEquals(gatewayId(id, 2), gatewayId(id, 2));
  assertEquals(gatewayId(id).length <= 36, true);
});

Deno.test("an admin's retry is a new message, so the gateway sends it", () => {
  const id = "9d2f0c1e-0000-4000-8000-000000000001";
  const first = gatewayId(id, 1);
  const second = gatewayId(id, 2);
  const third = gatewayId(id, 3);
  // the first send keeps the id it has always had
  assertEquals(first, `wallet-${id.replace(/-/g, "").slice(0, 24)}`);
  // and every later attempt is its own message, or the gateway answers 409 and
  // nothing reaches the customer
  assertEquals(second !== first, true);
  assertEquals(third !== second, true);
  assertEquals(third !== first, true);
  // a row written before the column existed still sends as the first attempt
  const row = {
    id,
    phone: "01012345678",
    order_code: "MK-7F3A2",
    amount_piasters: 500,
    attempts: 0,
    sim_number: 1,
    send_attempt: null,
  };
  assertEquals(sendRequest(row).id, first);
  assertEquals(sendRequest({ ...row, send_attempt: 2 }).id, second);
});
