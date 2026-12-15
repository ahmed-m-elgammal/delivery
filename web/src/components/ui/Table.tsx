'use client';

// A table the screens share: the header names the columns, numbers sit in
// tabular figures and are end-aligned, and a long cell wraps instead of
// stretching the row. Presentational only, so a screen keeps its own sorting
// and filtering where it already has it.
import type { ReactNode } from 'react';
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
  return (
    <div className={plain ? `${layout.tableWrap} ${layout.tableWrapPlain}` : layout.tableWrap}>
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
