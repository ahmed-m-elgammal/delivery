// Inline icon set: simple geometric strokes, no emoji (brand-v1.md), no
// network font. Every icon inherits currentColor and the icon size token.
import type { ReactNode, SVGProps } from 'react';
import styles from './ui.module.css';

type IconProps = SVGProps<SVGSVGElement> & { size?: 'sm' | 'md' };

function Glyph({ children, size = 'md', ...rest }: IconProps & { children: ReactNode }) {
  return (
    <svg
      viewBox="0 0 24 24"
      fill="none"
      stroke="currentColor"
      strokeWidth={1.8}
      strokeLinecap="round"
      strokeLinejoin="round"
      aria-hidden="true"
      focusable="false"
      className={size === 'sm' ? styles.iconSm : styles.iconMd}
      {...rest}
    >
      {children}
    </svg>
  );
}

export function IconBell(props: IconProps) {
  return (
    <Glyph {...props}>
      <path d="M6 8.5a6 6 0 0 1 12 0c0 6.5 2.5 8 2.5 8h-17S6 15 6 8.5Z" />
      <path d="M10.2 20.3a2 2 0 0 0 3.6 0" />
    </Glyph>
  );
}

export function IconReceipt(props: IconProps) {
  return (
    <Glyph {...props}>
      <path d="M6 3h12v18l-3-2-3 2-3-2-3 2V3Z" />
      <path d="M9 8h6M9 12h6" />
    </Glyph>
  );
}

export function IconHistory(props: IconProps) {
  return (
    <Glyph {...props}>
      <path d="M4 7h16M4 12h9M4 17h6" />
      <circle cx="17.5" cy="16.5" r="3.5" />
    </Glyph>
  );
}

export function IconClock(props: IconProps) {
  return (
    <Glyph {...props}>
      <circle cx="12" cy="12" r="8.5" />
      <path d="M12 7.5V12l3.2 1.9" />
    </Glyph>
  );
}

export function IconPercent(props: IconProps) {
  return (
    <Glyph {...props}>
      <path d="M18.5 5.5 5.5 18.5" />
      <circle cx="7.5" cy="7.5" r="2.4" />
      <circle cx="16.5" cy="16.5" r="2.4" />
    </Glyph>
  );
}

export function IconStore(props: IconProps) {
  return (
    <Glyph {...props}>
      <path d="M4 9.5h16V20H4z" />
      <path d="M4 9.5 5.8 4h12.4L20 9.5" />
      <path d="M9.5 20v-5h5v5" />
    </Glyph>
  );
}

export function IconWallet(props: IconProps) {
  return (
    <Glyph {...props}>
      <rect x="3" y="6" width="18" height="13" rx="2.6" />
      <path d="M3 10.5h18" />
      <circle cx="17" cy="15" r="1.1" fill="currentColor" stroke="none" />
    </Glyph>
  );
}

export function IconWalletStack(props: IconProps) {
  return (
    <Glyph {...props}>
      <rect x="3" y="4" width="15" height="10" rx="2.2" />
      <path d="M6 17h13a2 2 0 0 0 2-2V9" />
      <path d="M6 7.5h9" />
      <circle cx="14.2" cy="11.5" r="1" fill="currentColor" stroke="none" />
    </Glyph>
  );
}

export function IconPin(props: IconProps) {
  return (
    <Glyph {...props}>
      <path d="M12 21s7-5.6 7-11a7 7 0 1 0-14 0c0 5.4 7 11 7 11Z" />
      <circle cx="12" cy="10" r="2.5" />
    </Glyph>
  );
}

export function IconCheck(props: IconProps) {
  return (
    <Glyph {...props}>
      <path d="M5 12.5 10 17.5 19 7" />
    </Glyph>
  );
}

export function IconPhone(props: IconProps) {
  return (
    <Glyph {...props}>
      <path d="M6.6 3.5h2.9l1.5 4-2 1.4a11.4 11.4 0 0 0 5.6 5.6l1.4-2 4 1.5v2.9a2 2 0 0 1-2.2 2A16.6 16.6 0 0 1 4.6 5.7a2 2 0 0 1 2-2.2Z" />
    </Glyph>
  );
}

export function IconGlobe(props: IconProps) {
  return (
    <Glyph {...props}>
      <circle cx="12" cy="12" r="8.5" />
      <path d="M3.5 12h17" />
      <path d="M12 3.5c2.4 2.6 2.4 14.4 0 17M12 3.5c-2.4 2.6-2.4 14.4 0 17" />
    </Glyph>
  );
}

export function IconLogOut(props: IconProps) {
  return (
    <Glyph {...props}>
      <path d="M15 4h2.5A2.5 2.5 0 0 1 20 6.5v11A2.5 2.5 0 0 1 17.5 20H15" />
      <path d="M9.5 8 5.5 12l4 4" />
      <path d="M5.5 12h9" />
    </Glyph>
  );
}

export function IconVolume(props: IconProps) {
  return (
    <Glyph {...props}>
      <path d="M11 5 6.5 9H3v6h3.5L11 19V5Z" />
      <path d="M15.2 8.8a4.6 4.6 0 0 1 0 6.4" />
      <path d="M17.8 6.2a8.2 8.2 0 0 1 0 11.6" />
    </Glyph>
  );
}

export function IconVolumeOff(props: IconProps) {
  return (
    <Glyph {...props}>
      <path d="M11 5 6.5 9H3v6h3.5L11 19V5Z" />
      <path d="M15.5 9.5 20.5 14.5M20.5 9.5 15.5 14.5" />
    </Glyph>
  );
}

export function IconAlert(props: IconProps) {
  return (
    <Glyph {...props}>
      <path d="M12 4 2.9 20h18.2L12 4Z" />
      <path d="M12 10v4.2" />
      <circle cx="12" cy="17.2" r="0.7" fill="currentColor" stroke="none" />
    </Glyph>
  );
}

export function IconUser(props: IconProps) {
  return (
    <Glyph {...props}>
      <circle cx="12" cy="8.5" r="3.6" />
      <path d="M4.8 20a7.2 7.2 0 0 1 14.4 0" />
    </Glyph>
  );
}

export function IconEye(props: IconProps) {
  return (
    <Glyph {...props}>
      <path d="M2.5 12S6 5.8 12 5.8 21.5 12 21.5 12 18 18.2 12 18.2 2.5 12 2.5 12Z" />
      <circle cx="12" cy="12" r="2.8" />
    </Glyph>
  );
}

export function IconEyeOff(props: IconProps) {
  return (
    <Glyph {...props}>
      <path d="M4 4.5 20 19.5" />
      <path d="M9.6 6.3A9.8 9.8 0 0 1 12 6c6 0 9.5 6 9.5 6a17 17 0 0 1-2.9 3.4" />
      <path d="M6.3 8.2A17.6 17.6 0 0 0 2.5 12S6 18 12 18a9.6 9.6 0 0 0 3-.5" />
    </Glyph>
  );
}

export function IconRefresh(props: IconProps) {
  return (
    <Glyph {...props}>
      <path d="M20 12a8 8 0 1 1-2.4-5.7" />
      <path d="M20 4.2v4.6h-4.6" />
    </Glyph>
  );
}

export function IconChevronDown(props: IconProps) {
  return (
    <Glyph {...props}>
      <path d="M6 9.5 12 15.5 18 9.5" />
    </Glyph>
  );
}

export function IconMenu(props: IconProps) {
  return (
    <Glyph {...props}>
      <path d="M4 7h16" />
      <path d="M4 12h16" />
      <path d="M4 17h16" />
    </Glyph>
  );
}

export function IconClose(props: IconProps) {
  return (
    <Glyph {...props}>
      <path d="M6 6l12 12" />
      <path d="M18 6L6 18" />
    </Glyph>
  );
}

export function IconMore(props: IconProps) {
  return (
    <Glyph {...props}>
      <circle cx="12" cy="5.5" r="1.2" />
      <circle cx="12" cy="12" r="1.2" />
      <circle cx="12" cy="18.5" r="1.2" />
    </Glyph>
  );
}

export function IconSliders(props: IconProps) {
  return (
    <Glyph {...props}>
      <path d="M4 7h9M17 7h3M4 17h3M11 17h9" />
      <circle cx="15" cy="7" r="2" />
      <circle cx="9" cy="17" r="2" />
    </Glyph>
  );
}

export function IconTruck(props: IconProps) {
  return (
    <Glyph {...props}>
      <path d="M3 6.5h11v9H3zM14 10h4l3 3v2.5h-7" />
      <circle cx="7.5" cy="17.5" r="1.8" />
      <circle cx="17" cy="17.5" r="1.8" />
    </Glyph>
  );
}

export function IconFlag(props: IconProps) {
  return (
    <Glyph {...props}>
      <path d="M5 21V4M5 4.5h12l-2.2 4 2.2 4H5" />
    </Glyph>
  );
}

export function IconGauge(props: IconProps) {
  return (
    <Glyph {...props}>
      <path d="M4.5 17a8 8 0 1 1 15 0" />
      <path d="m12 13 4-4" />
    </Glyph>
  );
}

export function IconChart(props: IconProps) {
  return (
    <Glyph {...props}>
      <path d="M4 20V10M10 20V4M16 20v-7M21 20H3" />
    </Glyph>
  );
}

export function IconPhoto(props: IconProps) {
  return (
    <Glyph {...props}>
      <rect x="3" y="4" width="18" height="16" rx="2" />
      <circle cx="8.5" cy="9.5" r="1.5" />
      <path d="m4 17 5-5 4 4 2-2 5 5" />
    </Glyph>
  );
}

export function IconTag(props: IconProps) {
  return (
    <Glyph {...props}>
      <path d="M12.6 3H20a1 1 0 0 1 1 1v7.4a2 2 0 0 1-.6 1.4l-7.6 7.6a2 2 0 0 1-2.8 0l-6-6a2 2 0 0 1 0-2.8l7.6-7.6A2 2 0 0 1 12.6 3Z" />
      <circle cx="16.5" cy="7.5" r="1.3" />
    </Glyph>
  );
}

export function IconShield(props: IconProps) {
  return (
    <Glyph {...props}>
      <path d="M12 3.5 19 6v5.5c0 4.2-2.9 7.6-7 9-4.1-1.4-7-4.8-7-9V6l7-2.5Z" />
      <path d="m9 12 2 2 4-4" />
    </Glyph>
  );
}
export function IconSearch(props: IconProps) {
  return (
    <Glyph {...props}>
      <circle cx="11" cy="11" r="6.5" />
      <path d="m16 16 4.5 4.5" />
    </Glyph>
  );
}

export function IconPlus(props: IconProps) {
  return (
    <Glyph {...props}>
      <path d="M12 5v14M5 12h14" />
    </Glyph>
  );
}

export function IconInfo(props: IconProps) {
  return (
    <Glyph {...props}>
      <circle cx="12" cy="12" r="8.5" />
      <path d="M12 11v5M12 8.2v.1" />
    </Glyph>
  );
}
