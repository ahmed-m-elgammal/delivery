import { forwardRef } from 'react';
import type { HTMLAttributes, ReactNode } from 'react';
import styles from './bidi-text.module.css';

/**
 * One piece of free text a person wrote, rendered so it cannot reorder around
 * the words beside it.
 *
 * The bug this exists for: a vendor board card in Arabic showed a Latin street
 * address inline in an RTL line, and the house number jumped into the wrong
 * segment ("23 Sharia July, Hada'iq El Qobbah" read as "Sharia July, Hada'iq El
 * 23"). The text was not wrong, its direction was undecided: an unisolated
 * left-to-right run inside a right-to-left paragraph is reordered against the
 * paragraph, and the trailing number follows the paragraph's direction.
 *
 * `dir="auto"` decides the run's direction from its own first strong character,
 * and `unicode-bidi: isolate` keeps that decision inside the element, so the
 * surrounding Arabic cannot reach in. Both are set here rather than in one
 * screen's CSS: every address, customer name, vendor name, item name and note
 * goes through this component, so the next screen cannot forget.
 */
// A clamped note is still the customer's words, and a reader on a pointer
// device should be able to see all of them without the card growing, so the
// whole sentence arrives as `title` through ...rest alongside everything else a
// caller needs on the span.
export const BidiText = forwardRef<
  HTMLSpanElement,
  { children: ReactNode; className?: string } & HTMLAttributes<HTMLSpanElement>
>(function BidiText({ children, className, ...rest }, ref) {
  return (
    <span
      ref={ref}
      dir="auto"
      className={className ? `${styles.isolate} ${className}` : styles.isolate}
      {...rest}
    >
      {children}
    </span>
  );
});
