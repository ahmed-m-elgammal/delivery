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
  // the box while columns remain out of sight to the right, so the shared
  // stylesheet can fade that edge. It is set only while something is actually
  // hidden, so a table that fits keeps its full width.
  const wrap = useRef<HTMLDivElement>(null);
  useEffect(() => {
    const box = wrap.current;
    if (!box) return;
    const sync = () => {
      const hidden = box.scrollWidth - box.clientWidth - box.scrollLeft > 1;
      if (hidden) box.setAttribute('data-scroll', 'more');
      else box.removeAttribute('data-scroll');
    };
    sync();
    box.addEventListener('scroll', sync, { passive: true });
    window.addEventListener('resize', sync);
    // A test render has no ResizeObserver, and a table that never resizes still
    // needs the scroll and resize listeners above.
    const watched = typeof ResizeObserver === 'undefined' ? null : new ResizeObserver(sync);
    watched?.observe(box);
    return () => {
      box.removeEventListener('scroll', sync);
      window.removeEventListener('resize', sync);
      watched?.disconnect();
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
}: {
  children: ReactNode;
  numeric?: boolean;
}) {
  return (
    <th scope="col" className={numeric ? layout.tableNumeric : undefined}>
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
}: {
  children: ReactNode;
  numeric?: boolean;
  muted?: boolean;
  wrap?: boolean;
  colSpan?: number;
}) {
  const className = [numeric ? layout.tableNumeric : '', muted ? layout.tableCellMuted : '', wrap ? layout.tableCellWrap : '']
    .filter(Boolean)
    .join(' ');
  return (
    <td className={className || undefined} colSpan={colSpan}>
      {children}
    </td>
  );
}
