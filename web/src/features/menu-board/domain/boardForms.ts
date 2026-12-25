// The grid's forms, as shapes: what a form is pointed at, what a refusal was,
// and what the last send came to. Kept beside the grid's own types so the screen
// hook is the work and not the vocabulary.
import type { ImportWriteFailure } from '@/features/menu-import/data/menu-import-repository';

/** What the last add came to, said back to the vendor. Names stay unlocalized so the screen reads them in its language. */
export type AddNotice =
  | { kind: 'itemQueued'; nameAr: string; nameEn: string; columnAr: string; columnEn: string; alreadyThere: number }
  | { kind: 'columnAdded'; nameAr: string; nameEn: string }
  | { kind: 'renamed'; nameAr: string; nameEn: string }
  | { kind: 'columnRemovalQueued'; nameAr: string; nameEn: string }
  | { kind: 'failed'; code: ImportWriteFailure };

/** The catalog rename form, and the proposal it would queue (0320). */
export interface RenameState {
  open: boolean;
  columnKey: string | null;
}

export type RenameProblem =
  | 'nameMissing'
  | 'alreadyPending'
  | 'nameTaken'
  | 'notAllowed'
  | 'gone'
  | 'invalid'
  | 'failed';

export interface AddItemState {
  open: boolean;
  /** The column the form is pointed at, so a click on a column's own button needs no second choice. */
  columnKey: string | null;
}
