// Fixture data for the screens-first build (no backend yet). Times are
// generated relative to load so the countdown and "assigned 3 min ago" lines
// behave like the real board. Field names and shapes match the DTOs in
// domain/types.ts, which is what the Supabase view will return.
import type { OrdersBoard, VendorOrder } from '../domain/types';
import { vendorSettings } from '@/features/settings/domain/vendor-settings';

const MINUTE = 60_000;
const SECOND = 1_000;

function iso(nowMs: number, offsetMs: number): string {
  return new Date(nowMs + offsetMs).toISOString();
}

export function createMockBoard(nowMs: number): OrdersBoard {
  const alertMs = vendorSettings.vendorAlertMinutes * MINUTE;

  const orders: VendorOrder[] = [
    {
      partId: 'part-1042',
      number: '1042',
      statusCode: 'placed',
      status: 'new',
      fulfilment: 'delivery',
      deliveryMode: 'platform_riders',
      lines: [
        // a line note on purpose: the kitchen reads it under the dish, not in a
        // separate list at the bottom of the card
        { nameAr: 'شاورما فراخ', nameEn: 'Chicken shawarma', quantity: 2, note: 'No onions, please' },
        { nameAr: 'بيبسي', nameEn: 'Pepsi', quantity: 1 },
      ],
      // and one for the whole order (0232)
      note: 'Please ring the bell twice, the lift is broken.',
      itemCount: 3,
      totalPiasters: 8500,
      payment: 'cash_on_delivery',
      areaAr: 'شارع السلام',
      areaEn: 'El Salam St',
      placedAt: iso(nowMs, -12 * SECOND),
      // an order for now: the fixtures carry no slot (0352)
      scheduledFor: null,
      acceptDeadlineAt: iso(nowMs, alertMs - 12 * SECOND),
      acceptedAt: null,
      prepMinutes: null,
      rider: null,
      customer: { name: 'Mona Adel', phone: '01012345678' },
    },
    {
      partId: 'part-1041',
      number: '1041',
      statusCode: 'preparing',
      status: 'preparing',
      fulfilment: 'delivery',
      deliveryMode: 'platform_riders',
      lines: [
        { nameAr: 'فراخ مشوية', nameEn: 'Grilled chicken', quantity: 1 },
        { nameAr: 'أرز', nameEn: 'Rice', quantity: 1 },
      ],
      itemCount: 2,
      totalPiasters: 9500,
      payment: 'cash_on_delivery',
      // a Latin address on purpose: the demo shows the case that used to put the
      // house number in the wrong segment (BidiText, components/ui)
      areaAr: '23 Sharia July, Hada\'iq El Qobbah, Cairo',
      areaEn: '23 Sharia July, Hada\'iq El Qobbah, Cairo',
      placedAt: iso(nowMs, -22 * MINUTE),
      // an order for now: the fixtures carry no slot (0352)
      scheduledFor: null,
      acceptDeadlineAt: null,
      acceptedAt: iso(nowMs, -19 * MINUTE),
      prepMinutes: 18,
      rider: null,
      customer: { name: 'Karim Said', phone: '01098765432' },
    },
    {
      partId: 'part-1039',
      number: '1039',
      statusCode: 'preparing',
      status: 'preparing',
      fulfilment: 'delivery',
      deliveryMode: 'platform_riders',
      lines: [
        { nameAr: 'مشكل مشاوي', nameEn: 'Mixed grill', quantity: 2 },
        { nameAr: 'لحمي', nameEn: 'Lahmi', quantity: 1 },
      ],
      itemCount: 3,
      totalPiasters: 14000,
      payment: 'cash_on_delivery',
      areaAr: 'شارع الجيش',
      areaEn: 'El Geish St',
      placedAt: iso(nowMs, -34 * MINUTE),
      // an order for now: the fixtures carry no slot (0352)
      scheduledFor: null,
      acceptDeadlineAt: null,
      acceptedAt: iso(nowMs, -31 * MINUTE),
      prepMinutes: 20,
      rider: null,
    },
    {
      partId: 'part-1036',
      number: '1036',
      statusCode: 'ready_for_pickup',
      status: 'ready',
      fulfilment: 'pickup',
      deliveryMode: null,
      lines: [{ nameAr: 'طبق كفتة', nameEn: 'Kofta plate', quantity: 1 }],
      itemCount: 1,
      totalPiasters: 6000,
      payment: 'cash_on_delivery',
      areaAr: 'حي الزهور',
      areaEn: 'El Zohour',
      placedAt: iso(nowMs, -46 * MINUTE),
      // an order for now: the fixtures carry no slot (0352)
      scheduledFor: null,
      acceptDeadlineAt: null,
      acceptedAt: iso(nowMs, -43 * MINUTE),
      prepMinutes: 15,
      rider: null,
    },
    {
      partId: 'part-1033',
      number: '1033',
      statusCode: 'ready',
      status: 'ready',
      fulfilment: 'delivery',
      deliveryMode: 'own_riders',
      lines: [
        { nameAr: 'كباب', nameEn: 'Kebab', quantity: 2 },
        { nameAr: 'حمام محشي', nameEn: 'Stuffed pigeon', quantity: 1 },
        { nameAr: 'سلطة', nameEn: 'Salad', quantity: 1 },
      ],
      itemCount: 4,
      totalPiasters: 21000,
      payment: 'cash_on_delivery',
      areaAr: 'شارع السلام',
      areaEn: 'El Salam St',
      placedAt: iso(nowMs, -58 * MINUTE),
      // an order for now: the fixtures carry no slot (0352)
      scheduledFor: null,
      acceptDeadlineAt: null,
      acceptedAt: iso(nowMs, -52 * MINUTE),
      prepMinutes: 15,
      rider: {
        nameAr: 'حسن',
        nameEn: 'Hassan',
        assignedAt: iso(nowMs, -3 * MINUTE),
      },
    },
  ];

  return {
    orders,
    refused: [],
    todaySalesPiasters: 324_000,
    isBusy: false,
    busyUntil: null,
    serverTime: new Date(nowMs).toISOString(),
  };
}

/** The order that arrives while the vendor watches the board (demo stream). */
export function createIncomingOrder(nowMs: number): VendorOrder {
  return {
    partId: 'part-1045',
    number: '1045',
    statusCode: 'placed',
    status: 'new',
    fulfilment: 'delivery',
    deliveryMode: 'platform_riders',
    lines: [{ nameAr: 'كفتة مشوية', nameEn: 'Grilled kofta', quantity: 1 }],
    note: 'Extra tahini on the side, if you have it.',
    itemCount: 1,
    totalPiasters: 4500,
    payment: 'cash_on_delivery',
    areaAr: 'شارع النصر',
    areaEn: 'El Nasr St',
    placedAt: new Date(nowMs).toISOString(),
    // an order for now: the fixtures carry no slot (0352)
    scheduledFor: null,
    acceptDeadlineAt: new Date(nowMs + vendorSettings.vendorAlertMinutes * MINUTE).toISOString(),
    acceptedAt: null,
    prepMinutes: null,
    rider: null,
    customer: { name: 'Youssef Hany', phone: '01155512345' },
  };
}
