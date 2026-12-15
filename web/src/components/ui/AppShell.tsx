'use client';

import type { ReactNode } from 'react';
import {
  IconChart,
  IconClock,
  IconHistory,
  IconPercent,
  IconPhoto,
  IconPin,
  IconReceipt,
  IconStore,
  IconWallet,
} from './icons';
import { NavShell, type NavEntry } from './NavShell';
import { VENDOR_COMPACT_AT, VENDOR_NAV, VENDOR_PRIMARY_KEYS } from './nav-model';

/** One icon per vendor destination, keyed like VENDOR_NAV. */
const VENDOR_ICONS: Record<string, ReactNode> = {
  orders: <IconReceipt />,
  menu: <IconStore />,
  hours: <IconClock />,
  promos: <IconPercent />,
  history: <IconHistory />,
  branch: <IconPin />,
  branding: <IconPhoto />,
  insights: <IconChart />,
  payouts: <IconWallet />,
};

const NAV_ITEMS: NavEntry[] = VENDOR_NAV.map((spec) => ({
  ...spec,
  icon: VENDOR_ICONS[spec.key],
}));

/** Sidebar frame for every vendor screen, and phone chrome below 899. */
export function AppShell({
  activeKey,
  onSignOut,
  fixture = false,
  children,
}: {
  activeKey: string;
  onSignOut: () => void;
  /** This screen still shows fixture data. The Demo data pill shows only then (or in a demo build). */
  fixture?: boolean;
  children: ReactNode;
}) {
  return (
    <NavShell
      activeKey={activeKey}
      onSignOut={onSignOut}
      fixture={fixture}
      items={NAV_ITEMS}
      primaryKeys={VENDOR_PRIMARY_KEYS}
      subtitleKey="brand.vendorArea"
      compactAt={VENDOR_COMPACT_AT}
    >
      {children}
    </NavShell>
  );
}
