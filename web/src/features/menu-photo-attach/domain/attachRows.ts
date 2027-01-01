// Turns the photo map into a plan: which catalogue row points at which item,
// and what stands in the way of the rest. Nothing here writes anything; the
// screen shows the plan and the vendor confirms.
//
// The map's rows come from Ali's own catalogue file, and the items in the shop
// were created from those same rows by the menu import, so a row is matched on
// its name and its category exactly, after trimming and collapsing runs of
// spaces. No fuzzy matching: a wrong picture on the wrong product is worse than
// a row that is listed as unmatched and attached by hand later.

/** The key shape the photo gateway serves: menus/<shop uuid>/<file>.<ext>. */
const KEY_SHAPE = /^menus\/([0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12})\/([0-9a-f-]{36})\.(webp|jpg|png)$/;

export interface MapRow {
  /** Spreadsheet row number, header being row 1, so the vendor can find it. */
  line: number;
  name: string;
  category: string;
  photo: string;
}

export interface ShopItem {
  id: string;
  nameEn: string;
  nameAr: string;
  categoryId: string | null;
  imageKey: string;
}

export interface ShopCategory {
  id: string;
  nameEn: string;
  nameAr: string;
}

export type AttachStatus =
  /** the picture will be written onto this item */
  | 'attach'
  /** the item already points at this exact picture */
  | 'sameKey'
  /** the item has another picture, and replacing it was not asked for */
  | 'alreadySet'
  /** no item in this shop has that name and category */
  | 'noItem'
  /** two items in this shop do: nothing is written */
  | 'ambiguous'
  /** the picture key is not this shop's, or not a key the gateway serves */
  | 'badKey'
  /** an earlier row in the same map already claims this item */
  | 'duplicate'
  /** the run asked the bucket for this picture and it is not there */
  | 'notInBucket';

export interface PlannedRow extends MapRow {
  status: AttachStatus;
  /** The item the row lands on, or null when it lands on nothing. */
  itemId: string | null;
  /** The item's picture now, so the screen can show what would be replaced. */
  currentKey: string;
}

export type AttachCounts = Record<AttachStatus, number>;

export interface AttachPlan {
  rows: PlannedRow[];
  counts: AttachCounts;
  /** Rows that will be written when the vendor confirms. */
  toAttach: number;
}

/** Trimmed, case-folded, runs of spaces collapsed: what two rows are compared on. */
export function matchKey(text: string): string {
  return text.trim().toLowerCase().replace(/\s+/g, ' ');
}

/** Why a picture key cannot be written onto this shop's item, or null when it can. */
export function keyProblem(key: string, vendorId: string): 'shape' | 'otherShop' | null {
  const match = KEY_SHAPE.exec(key.trim());
  if (!match) return 'shape';
  return match[1] === vendorId.toLowerCase() ? null : 'otherShop';
}

/** The index of items by what a map row would say about them. */
function indexItems(items: ShopItem[], categories: ShopCategory[]): Map<string, string[]> {
  const categoryName = new Map<string, string>();
  for (const category of categories) {
    if (category.nameEn) categoryName.set(category.id, category.nameEn);
    else if (category.nameAr) categoryName.set(category.id, category.nameAr);
  }
  const index = new Map<string, string[]>();
  for (const item of items) {
    const name = item.nameEn || item.nameAr;
    if (!name) continue;
    const category = item.categoryId ? (categoryName.get(item.categoryId) ?? '') : '';
    const key = `${matchKey(name)}\u0000${matchKey(category)}`;
    const found = index.get(key);
    if (found) found.push(item.id);
    else index.set(key, [item.id]);
  }
  return index;
}

/**
 * One plan for one map file against one shop.
 *
 * `replaceExisting` is off by default and is the only way this ever takes a
 * picture away from an item that already has one: the screen asks for it in
 * words, and the plan says how many items it would overwrite before anything is
 * written.
 */
export function planAttachment({
  rows,
  items,
  categories,
  vendorId,
  replaceExisting = false,
}: {
  rows: MapRow[];
  items: ShopItem[];
  categories: ShopCategory[];
  vendorId: string;
  replaceExisting?: boolean;
}): AttachPlan {
  const index = indexItems(items, categories);
  const byId = new Map(items.map((item) => [item.id, item]));
  const claimed = new Set<string>();
  const counts: AttachCounts = {
    attach: 0,
    sameKey: 0,
    alreadySet: 0,
    noItem: 0,
    ambiguous: 0,
    badKey: 0,
    duplicate: 0,
    notInBucket: 0,
  };

  const planned = rows.map((row): PlannedRow => {
    const base = { ...row, itemId: null, currentKey: '' };
    const problem = keyProblem(row.photo, vendorId);
    if (problem) {
      counts.badKey += 1;
      return { ...base, status: 'badKey' };
    }
    const found = index.get(`${matchKey(row.name)}\u0000${matchKey(row.category)}`) ?? [];
    if (found.length === 0) {
      counts.noItem += 1;
      return { ...base, status: 'noItem' };
    }
    if (found.length > 1) {
      counts.ambiguous += 1;
      return { ...base, status: 'ambiguous' };
    }
    const itemId = found[0] as string;
    const item = byId.get(itemId);
    const currentKey = item?.imageKey ?? '';
    const withItem = { ...base, itemId, currentKey };
    if (claimed.has(itemId)) {
      counts.duplicate += 1;
      return { ...withItem, status: 'duplicate' };
    }
    claimed.add(itemId);
    if (currentKey === row.photo.trim()) {
      counts.sameKey += 1;
      return { ...withItem, status: 'sameKey' };
    }
    if (currentKey !== '' && !replaceExisting) {
      counts.alreadySet += 1;
      return { ...withItem, status: 'alreadySet' };
    }
    counts.attach += 1;
    return { ...withItem, status: 'attach' };
  });

  return { rows: planned, counts, toAttach: counts.attach };
}

/** The rows a run will write, in file order. */
export function rowsToAttach(plan: AttachPlan): PlannedRow[] {
  return plan.rows.filter((row) => row.status === 'attach');
}

/** The rows the vendor has to deal with by hand, in file order. */
export function rowsToFix(plan: AttachPlan): PlannedRow[] {
  return plan.rows.filter(
    (row) => row.status === 'noItem' || row.status === 'ambiguous' || row.status === 'badKey' || row.status === 'notInBucket',
  );
}
