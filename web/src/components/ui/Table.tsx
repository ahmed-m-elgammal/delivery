'use client';

// A table the screens share: the header names the columns, numbers sit in
// tabular figures and are end-aligned, and a long cell wraps instead of
// stretching the row. Presentational only, so a screen keeps its own sorting
// and filtering where it already has it.
import { useEffect, useRef, type ReactNode } from 'react';
import layout from './layout.module.css';

export function Table({
  children,
  label,
  plain = false,
}: {
  children: ReactNode;
  label?: string;
  /** Inside a card the table needs no frame of its own. */
  plain?: boolean;
}) {
  // On a phone a wide table scrolls sideways, and a cut-off column with
  // nothing to show for it reads as a broken table. data-scroll="more" marks
  // the box while columns remain out of sight on the side the reader has not
  // reached, so the shared stylesheet can fade that edge. It is set only while
  // something is actually hidden, so a table that fits keeps its full width.
  const wrap = useRef<HTMLDivElement>(null);
  useEffect(() => {
    const box = wrap.current;
    if (!box) return;
    const sync = () => {
      // Arabic runs the other way: Chrome reports scrollLeft from 0 at the
      // start down to minus the overflow at the far end, so the distance
      // still to travel is the overflow minus its magnitude, either direction.
      const overflow = box.scrollWidth - box.clientWidth;
      const hidden = overflow - Math.abs(box.scrollLeft);
      if (hidden > 1) box.setAttribute('data-scroll', 'more');
      else box.removeAttribute('data-scroll');
    };
    sync();
    box.addEventListener('scroll', sync, { passive: true });
    window.addEventListener('resize', sync);
    // A test render has no ResizeObserver, and a table that never resizes still
    // needs the scroll and resize listeners above.
    const watched = typeof ResizeObserver === 'undefined' ? null : new ResizeObserver(sync);
    watched?.observe(box);
    // A language switch rewrites every cell, so the table's own width changes
    // while the box's does not: watch the table too, or a table masked in
    // English keeps its mask in Arabic.
    const grid = box.firstElementChild;
    if (grid) watched?.observe(grid);
    // A switch that keeps the width (English to another left-to-right locale)
    // still changes the direction, so re-read on that too.
    const flipped =
      typeof MutationObserver === 'undefined'
        ? null
        : new MutationObserver(sync);
    flipped?.observe(document.documentElement, { attributes: true, attributeFilter: ['dir', 'lang'] });
    return () => {
      box.removeEventListener('scroll', sync);
      window.removeEventListener('resize', sync);
      watched?.disconnect();
      flipped?.disconnect();
    };
  }, []);

  return (
    <div
      ref={wrap}
      className={plain ? `${layout.tableWrap} ${layout.tableWrapPlain}` : layout.tableWrap}
    >
      <table className={layout.table} aria-label={label}>
        {children}
      </table>
    </div>
  );
}

export function TableHead({ children }: { children: ReactNode }) {
  return <thead>{children}</thead>;
}

export function TableBody({ children }: { children: ReactNode }) {
  return <tbody>{children}</tbody>;
}

export function TableRow({ children }: { children: ReactNode }) {
  return <tr>{children}</tr>;
}

export function TableHeaderCell({
  children,
  numeric = false,
  className,
}: {
  children: ReactNode;
  numeric?: boolean;
  /** A screen's own class, for a column that has to change shape on a phone. */
  className?: string;
}) {
  const composed = [numeric ? layout.tableNumeric : '', className ?? '']
    .filter(Boolean)
    .join(' ');
  return (
    <th scope="col" className={composed || undefined}>
      {children}
    </th>
  );
}

export function TableRowHeader({ children }: { children: ReactNode }) {
  return <th scope="row">{children}</th>;
}

export function TableCell({
  children,
  numeric = false,
  muted = false,
  wrap = false,
  colSpan,
  className,
}: {
  children: ReactNode;
  numeric?: boolean;
  muted?: boolean;
  wrap?: boolean;
  colSpan?: number;
  /** A screen's own class, for a cell that has to change shape on a phone. */
  className?: string;
}) {
  const composed = [
    numeric ? layout.tableNumeric : '',
    muted ? layout.tableCellMuted : '',
    wrap ? layout.tableCellWrap : '',
    className ?? '',
  ]
    .filter(Boolean)
    .join(' ');
  return (
    <td className={composed || undefined} colSpan={colSpan}>
      {children}
    </td>
  );
}
