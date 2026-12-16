'use client';

// Tabs inside one screen: a row of destinations under a rule, with the active
// one marked by a crimson underline and its own weight, never by colour alone.
//
// The row is a real tablist, so the role is not a costume: one tab stop with
// the arrows, Home and End moving both selection and focus, aria-selected on
// the active tab, and aria-controls pointing at the panel the caller renders
// for it. A row that narrows a list rather than switching a panel is not a
// tablist and should not use this; the console's filter chips are buttons with
// aria-pressed.
import { useRef, type KeyboardEvent, type ReactNode } from 'react';
import layout from './layout.module.css';

export interface TabItem {
  key: string;
  label: string;
  icon?: ReactNode;
}

/** The id a tab carries, and the id of the panel it controls. */
export const tabId = (base: string, key: string) => `${base}-tab-${key}`;
export const panelId = (base: string, key: string) => `${base}-panel-${key}`;

export function Tabs({
  items,
  activeKey,
  onSelect,
  label,
  idBase,
}: {
  items: TabItem[];
  activeKey: string;
  onSelect: (key: string) => void;
  /** The accessible name of the tab row. */
  label: string;
  /** Prefix for the tab and panel ids, so each row's aria-controls resolves. */
  idBase: string;
}) {
  const buttons = useRef<Record<string, HTMLButtonElement | null>>({});

  // One tab stop for the whole row: the arrows move along it and take the
  // selection with them, Home and End jump to the ends, and the arrow that
  // means "forward" follows the reading direction.
  const onKeyDown = (event: KeyboardEvent<HTMLDivElement>) => {
    const index = items.findIndex((item) => item.key === activeKey);
    if (index < 0) return;
    const dir = event.currentTarget.closest('[dir]')?.getAttribute('dir');
    const rtl =
      dir === 'rtl' ||
      (dir === null && typeof getComputedStyle === 'function'
        ? getComputedStyle(event.currentTarget).direction === 'rtl'
        : false);
    const forward = rtl ? -1 : 1;
    let next: number;
    if (event.key === 'ArrowRight') next = index + forward;
    else if (event.key === 'ArrowLeft') next = index - forward;
    else if (event.key === 'Home') next = 0;
    else if (event.key === 'End') next = items.length - 1;
    else return;
    event.preventDefault();
    const target = items[(next + items.length) % items.length];
    if (!target) return;
    onSelect(target.key);
    buttons.current[target.key]?.focus();
  };

  return (
    <div className={layout.tabs} role="tablist" aria-label={label} onKeyDown={onKeyDown}>
      {items.map((item) => {
        const active = item.key === activeKey;
        return (
          <button
            key={item.key}
            ref={(node) => {
              buttons.current[item.key] = node;
            }}
            id={tabId(idBase, item.key)}
            type="button"
            role="tab"
            aria-selected={active}
            aria-controls={panelId(idBase, item.key)}
            tabIndex={active ? 0 : -1}
            className={active ? `${layout.tab} ${layout.tabActive}` : layout.tab}
            onClick={() => onSelect(item.key)}
          >
            {item.icon}
            {item.label}
          </button>
        );
      })}
    </div>
  );
}
