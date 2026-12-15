'use client';

// Tabs inside one screen: a row of destinations under a rule, with the active
// one marked by a crimson underline and its own weight, never by colour alone.
import type { ReactNode } from 'react';
import layout from './layout.module.css';

export interface TabItem {
  key: string;
  label: string;
  icon?: ReactNode;
}

export function Tabs({
  items,
  activeKey,
  onSelect,
  label,
}: {
  items: TabItem[];
  activeKey: string;
  onSelect: (key: string) => void;
  /** The accessible name of the tab row. */
  label: string;
}) {
  return (
    <div className={layout.tabs} role="tablist" aria-label={label}>
      {items.map((item) => {
        const active = item.key === activeKey;
        return (
          <button
            key={item.key}
            type="button"
            role="tab"
            aria-selected={active}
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
