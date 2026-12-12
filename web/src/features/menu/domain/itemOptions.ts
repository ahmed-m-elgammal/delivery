// An item's choices as the dashboard reads them: the groups an item offers, the
// options inside them, and the add-on each one costs.
//
// The server has the whole write path already (0164 prices a selection, 0168
// writes a group set, 0171 is the vendor's door), so this file only reads. The
// select shape is the customer app's (catalog_gateway: an item embedded with
// item_option_groups -> option_groups -> options), read through row level
// security, which already limits options to a live vendor's items (0022).

export type OptionKind = 'choice' | 'extra';

export interface ItemOption {
  nameAr: string;
  nameEn: string;
  /** Add-on in piasters; 0 is a free choice. */
  pricePiasters: number;
  available: boolean;
}

export interface ItemOptionGroup {
  nameAr: string;
  nameEn: string;
  kind: OptionKind;
  minSelect: number;
  /** null means no cap (only an 'extra' group can leave it open). */
  maxSelect: number | null;
  options: ItemOption[];
}

type Localized = { ar?: unknown; en?: unknown } | null | undefined;

function text(value: unknown): string {
  return typeof value === 'string' ? value : '';
}

/** One embedded row of the read: item_option_groups -> option_groups -> options. */
export interface ItemOptionGroupRow {
  sort_order?: number | null;
  option_groups?: {
    name?: Localized;
    kind?: unknown;
    min_select?: unknown;
    max_select?: unknown;
    options?: Array<{
      name?: Localized;
      price?: unknown;
      is_available?: unknown;
      sort_order?: number | null;
    }> | null;
  } | null;
}

/**
 * The embedded rows as groups in the order the vendor put them in. A row that
 * does not parse is skipped rather than thrown on: one odd group must not take
 * the whole editor down.
 */
export function parseItemOptionGroups(rows: ItemOptionGroupRow[]): ItemOptionGroup[] {
  const groups: ItemOptionGroup[] = [];
  for (const row of [...rows].sort((a, b) => (a.sort_order ?? 0) - (b.sort_order ?? 0))) {
    const group = row.option_groups;
    if (!group) continue;
    const kind = group.kind === 'extra' ? 'extra' : 'choice';
    const options = [...(group.options ?? [])]
      .sort((a, b) => (a.sort_order ?? 0) - (b.sort_order ?? 0))
      .map((option) => ({
        nameAr: text(option.name?.ar),
        nameEn: text(option.name?.en),
        pricePiasters: Number(option.price ?? 0),
        available: option.is_available !== false,
      }));
    groups.push({
      nameAr: text(group.name?.ar),
      nameEn: text(group.name?.en),
      kind,
      minSelect: Number(group.min_select ?? 0),
      maxSelect:
        group.max_select === null || group.max_select === undefined ? null : Number(group.max_select),
      options,
    });
  }
  return groups;
}
