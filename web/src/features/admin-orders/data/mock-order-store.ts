// Demo order data shared by the list and the live board, so an action taken on
// one screen shows on the other. Times are relative to when the page opened so
// the elapsed minutes on the cards always look like a working evening. Demo
// phone numbers use the 0100000xxxx range and belong to nobody.
import type { AdminRider } from '../domain/order-actions';
import type { AdminOrderRow, OrderStatusStep } from '../domain/orders';

const MINUTE_MS = 60_000;

export const STEPS: OrderStatusStep[] = [
  { code: 'placed', labelKey: 'admin.orders.step.placed', tone: 'warning', isFinal: false },
  { code: 'preparing', labelKey: 'admin.orders.step.preparing', tone: 'primary', isFinal: false },
  { code: 'ready', labelKey: 'admin.orders.step.ready', tone: 'primary', isFinal: false },
  { code: 'on_the_way', labelKey: 'admin.orders.step.onTheWay', tone: 'primary', isFinal: false },
  { code: 'delivered', labelKey: 'admin.orders.step.delivered', tone: 'success', isFinal: true },
  { code: 'cancelled', labelKey: 'admin.orders.step.cancelled', tone: 'error', isFinal: true },
];

export const RIDERS: AdminRider[] = [
  { id: 'r1', name: 'محمود سالم', phone: '01000000011', online: true, activeOrders: 1 },
  { id: 'r2', name: 'أحمد فتحي', phone: '01000000012', online: true, activeOrders: 0 },
  { id: 'r3', name: 'كريم عادل', phone: '01000000013', online: false, activeOrders: 0 },
];

const ABU: [string, string] = ['أبو طارق', 'Abu Tarek'];
const PIZZA: [string, string] = ['بيتزا كورنر', 'Pizza Corner'];
const SALAM: [string, string] = ['ماركت السلام', 'El Salam Market'];

type Extra = Partial<AdminOrderRow>;

function order(
  n: number,
  agoMinutes: number,
  statusCode: string,
  vendors: [string, string][],
  totalPiasters: number,
  customer: AdminOrderRow['customer'],
  addressLine: string,
  itemCount: number,
  itemPreview: AdminOrderRow['itemPreview'],
  extra: Extra = {},
): AdminOrderRow {
  return {
    id: `o${n}`,
    code: `MK-${1060 + n}`,
    placedAt: new Date(Date.now() - agoMinutes * MINUTE_MS).toISOString(),
    statusCode,
    vendorNamesAr: vendors.map(([ar]) => ar),
    vendorNamesEn: vendors.map(([, en]) => en),
    fulfilment: 'delivery',
    deliveryMode: 'platform_riders',
    totalPiasters,
    discountPiasters: 0,
    promoCode: '',
    paymentMethod: 'cash',
    itemCount,
    itemPreview,
    customer,
    addressLine,
    location: { lat: 31.1265, lon: 33.8021 },
    rider: null,
    waitingForRider: statusCode === 'ready' && (extra.rider ?? null) === null,
    cancelReason: '',
    needsConfirmationCall: false,
    ...extra,
  };
}

const RIDER_1 = { name: RIDERS[0]?.name ?? '', phone: RIDERS[0]?.phone ?? '' };

const rows: AdminOrderRow[] = [
  // a packed order nobody has picked up: the one row on this screen that says a
  // rider is the thing missing, so the plain line can be read and driven
  order(10, 26, 'ready', [ABU], 19000, { name: 'سلمى فؤاد', phone: '01000000010' },
    'شارع الجيش، عمارة ٢١، الدور الثاني', 2,
    [{ nameAr: 'شاورما فراخ', nameEn: 'Chicken shawarma', quantity: 2 }]),
  order(9, 2, 'placed', [ABU], 27000, { name: 'سارة محمد', phone: '01000000001' },
    'شارع الجمهورية، عمارة ٤، الدور الثالث', 3,
    [{ nameAr: 'فراخ مشوية', nameEn: 'Grilled chicken', quantity: 2, note: 'مش حار' }, { nameAr: 'بطاطس', nameEn: 'Fries', quantity: 1 }],
    { note: 'خبط على الباب مرتين، الأسانسير بايظ.' }),
  order(8, 14, 'placed', [PIZZA], 15250, { name: 'يوسف إبراهيم', phone: '01000000002' },
    'حي السلام، بجوار الصيدلية', 2,
    [{ nameAr: 'بيتزا مارجريتا', nameEn: 'Margherita pizza', quantity: 2 }],
    { needsConfirmationCall: true, deliveryMode: 'own_riders', discountPiasters: 2500, promoCode: 'WELCOME10' }),
  order(7, 22, 'preparing', [ABU, SALAM], 38000, { name: 'منى خالد', phone: '01000000003' },
    'شارع بورسعيد، برج النيل، شقة ١٢', 6,
    [{ nameAr: 'كباب', nameEn: 'Kebab', quantity: 2 }, { nameAr: 'أرز', nameEn: 'Rice', quantity: 2 }],
    { waitingForRider: true }),
  order(6, 35, 'preparing', [SALAM], 21000, { name: 'عمر حسن', phone: '01000000004' },
    'استلام من الفرع', 4,
    [{ nameAr: 'خضار طازة', nameEn: 'Fresh vegetables', quantity: 4 }],
    { fulfilment: 'pickup', location: null }),
  order(5, 48, 'on_the_way', [ABU], 26500, { name: 'هدى علي', phone: '01000000005' },
    'المنطقة الثالثة، فيلا ٩', 3,
    [{ nameAr: 'مشاوي مشكلة', nameEn: 'Mixed grill', quantity: 1 }, { nameAr: 'سلطة', nameEn: 'Salad', quantity: 2 }],
    { rider: RIDER_1 }),
  order(4, 70, 'delivered', [PIZZA], 12000, { name: 'مصطفى سعيد', phone: '01000000006' },
    'شارع النصر، عمارة ١٥', 1, [{ nameAr: 'بيتزا مشروم', nameEn: 'Mushroom pizza', quantity: 1 }],
    { rider: RIDER_1 }),
  order(3, 95, 'cancelled', [SALAM], 17500, { name: 'ياسمين طارق', phone: '01000000007' },
    'حي الزهور، بجوار المسجد', 5, [{ nameAr: 'مكرونة', nameEn: 'Pasta', quantity: 5 }],
    { discountPiasters: 1500, promoCode: 'FREEDEL' }),
  order(2, 130, 'delivered', [PIZZA, ABU], 41000, { name: 'كريم أحمد', phone: '01000000008' },
    'شارع الجيش، برج السلام', 7,
    [{ nameAr: 'بيتزا سوبريم', nameEn: 'Supreme pizza', quantity: 3 }, { nameAr: 'فراخ مشوية', nameEn: 'Grilled chicken', quantity: 2 }],
    { rider: { name: RIDERS[1]?.name ?? '', phone: RIDERS[1]?.phone ?? '' } }),
  order(1, 190, 'delivered', [SALAM], 33750, { name: 'نهى فؤاد', phone: '01000000009' },
    'حي الأمل، شارع المدارس', 6, [{ nameAr: 'مشتريات البيت', nameEn: 'House groceries', quantity: 6 }],
    { rider: RIDER_1 }),
];

type Listener = (row: AdminOrderRow) => void;
const listeners = new Set<Listener>();

export function allOrders(): AdminOrderRow[] {
  return rows.map((row) => ({ ...row }));
}

export function findOrder(id: string): AdminOrderRow | undefined {
  return rows.find((row) => row.id === id);
}

/** Replaces a row and tells the screens that are listening (the live board). */
export function saveOrder(next: AdminOrderRow): AdminOrderRow {
  const index = rows.findIndex((row) => row.id === next.id);
  if (index >= 0) rows[index] = next;
  listeners.forEach((listener) => listener(next));
  return next;
}

export function onOrderSaved(listener: Listener): () => void {
  listeners.add(listener);
  return () => listeners.delete(listener);
}
