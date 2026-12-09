// The menu as a board: one column per section, the vendor's items inside their
// section, and one tray that takes an item off the menu. Pure functions only,
// so the drop rules are testable without a browser.
//
// What the board may promise is set by the database, not by the drag. A section
// move is a pending item_edits row that an admin approves (migration 0116), the
// vendor cannot withdraw it once sent, and sort_order is not part of the edit
// vocabulary, so an item lands in its new section at whatever rank its old
// number gives it. The board therefore moves an item between sections and never
// reorders one, and it never writes a live row.
import type { MenuCategory, MenuItem } from '../../menu/domain/menu.ts';

export interface BoardColumn {
  category: MenuCategory;
  items: MenuItem[];
}

export interface MenuBoardLayout {
  columns: BoardColumn[];
  /**
   * Items in no section, or in a section this vendor no longer has. They get a
   * column of their own so nothing disappears from the menu screen, but that
   * column is not a drop target: category_id must be a live section of this
   * vendor, so an item cannot be written back to "no section". An item here can
   * still be dragged out into a real section.
   */
  loose: MenuItem[];
}

export function layoutMenuBoard(
  categories: MenuCategory[],
  items: MenuItem[],
): MenuBoardLayout {
  const known = new Set(categories.map((category) => category.id));
  return {
    columns: categories.map((category) => ({
      category,
      items: items.filter((item) => item.categoryId === category.id),
    })),
    loose: items.filter((item) => item.categoryId === null || !known.has(item.categoryId)),
  };
}

/** Where a carried item was let go. */
export type DropTarget = { kind: 'section'; categoryId: string } | { kind: 'remove' };

export type BlockedReason = 'pending' | 'sameSection' | 'unknownSection';

export type DropDecision =
  | { kind: 'none' }
  | { kind: 'blocked'; reason: BlockedReason }
  | { kind: 'move'; item: MenuItem; to: MenuCategory }
  | { kind: 'archive'; item: MenuItem };

/**
 * An item with a proposal already waiting cannot be asked for again: the
 * database keeps one pending row per item, and the vendor has no way to
 * withdraw the one that is there.
 */
export function canDrag(item: MenuItem): boolean {
  return !item.pendingEdit;
}

/** Whether a section may light up while this item is being carried. */
export function isDropTarget(
  item: MenuItem,
  categoryId: string,
  categories: MenuCategory[],
): boolean {
  if (!canDrag(item) || categoryId === item.categoryId) return false;
  return categories.some((category) => category.id === categoryId);
}

/**
 * What a drop means. The caller shows the confirmation for a move or a removal
 * and never sends anything from here: this decides, the vendor confirms, then
 * one pending row is inserted.
 */
export function resolveDrop(
  item: MenuItem,
  target: DropTarget | null,
  categories: MenuCategory[],
): DropDecision {
  if (!target) return { kind: 'none' };
  if (!canDrag(item)) return { kind: 'blocked', reason: 'pending' };
  if (target.kind === 'remove') return { kind: 'archive', item };
  if (target.categoryId === item.categoryId) return { kind: 'blocked', reason: 'sameSection' };
  const to = categories.find((category) => category.id === target.categoryId);
  if (!to) return { kind: 'blocked', reason: 'unknownSection' };
  return { kind: 'move', item, to };
}

/** The sections a card's keyboard path may offer, in board order, never its own. */
export function moveTargets(item: MenuItem, categories: MenuCategory[]): MenuCategory[] {
  if (!canDrag(item)) return [];
  return categories.filter((category) => category.id !== item.categoryId);
}
