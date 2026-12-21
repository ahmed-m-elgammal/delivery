'use client';

import type { ReactNode } from 'react';
import {
  IconBell,
  IconChart,
  IconCheck,
  IconClock,
  IconFlag,
  IconGauge,
  IconGlobe,
  IconHistory,
  IconPercent,
  IconPin,
  IconReceipt,
  IconShield,
  IconSliders,
  IconStore,
  IconTag,
  IconTruck,
  IconUser,
  IconWallet,
  IconWalletStack,
} from './icons';
import { NavShell, type NavEntry } from './NavShell';
import { adminInviteEnabled } from '@/features/admin-admins/domain/feature-flag';
import { isDemoBackend } from '@/lib/supabase';
import { ADMIN_COMPACT_AT, ADMIN_NAV, ADMIN_PRIMARY_KEYS } from './nav-model';

/** One icon per admin destination, keyed like ADMIN_NAV. */
const ADMIN_ICONS: Record<string, ReactNode> = {
  overview: <IconGauge />,
  board: <IconBell />,
  vendors: <IconStore />,
  orders: <IconReceipt />,
  customers: <IconUser />,
  riders: <IconTruck />,
  settlements: <IconWallet />,
  approvals: <IconCheck />,
  offers: <IconPercent />,
  promos: <IconTag />,
  wallet: <IconWallet />,
  wallets: <IconWalletStack />,
  analytics: <IconChart />,
  ops: <IconClock />,
  dispatch: <IconFlag />,
  stuck: <IconPin />,
  growth: <IconGlobe />,
  audit: <IconHistory />,
  admins: <IconShield />,
  settings: <IconSliders />,
};

// A row whose screen needs something this build does not have (the invite needs
// its edge function deployed) is left out rather than shown and broken.
// The admins row is gated by the invite function, except in a demo build: there
// the screen renders a demo dataset, so the row has to be reachable without
// typing its address.
const VISIBLE_NAV = ADMIN_NAV.filter(
  (spec) => spec.key !== 'admins' || adminInviteEnabled || isDemoBackend,
);

const NAV_ITEMS: NavEntry[] = VISIBLE_NAV.map((spec) => ({
  ...spec,
  icon: ADMIN_ICONS[spec.key],
}));

/** Sidebar frame for every admin screen, and phone chrome below 768. */
export function AdminShell({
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
    // The design layer's console rules live under [data-surface='admin'] so the
    // vendor dashboard keeps its own tokens and CSS untouched (Ali's scope rule).
    <div data-surface="admin">
      <NavShell
        activeKey={activeKey}
        onSignOut={onSignOut}
        fixture={fixture}
        items={NAV_ITEMS}
        primaryKeys={ADMIN_PRIMARY_KEYS}
        subtitleKey="admin.brandArea"
        compactAt={ADMIN_COMPACT_AT}
      >
        {children}
      </NavShell>
    </div>
  );
}
