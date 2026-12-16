import type { Metadata, Viewport } from 'next';
import localFont from 'next/font/local';
import { SessionGate } from '@/features/auth/presentation/components/SessionGate';
import { BranchStatusProvider } from '@/features/hours/presentation/BranchStatusProvider';
import { VendorGate } from '@/features/session/presentation/components/VendorGate';
import { VendorSessionProvider } from '@/features/session/presentation/VendorSessionProvider';
import { ServiceWorkerRegister } from '@/features/pwa/presentation/ServiceWorkerRegister';
import { LocaleProvider } from '@/i18n';
import './globals.css';

// Cairo is self-hosted and inlined at build time (next/font), so the dashboard
// never asks Google for a font at runtime and the previews show the real face.
// The three files are the font's own subsets; the browser picks per glyph.
const cairoArabic = localFont({
  src: './fonts/cairo-arabic.woff2',
  weight: '400 700',
  style: 'normal',
  display: 'swap',
  variable: '--font-cairo-arabic',
  preload: true,
});

const cairoLatin = localFont({
  src: './fonts/cairo-latin.woff2',
  weight: '400 700',
  style: 'normal',
  display: 'swap',
  variable: '--font-cairo-latin',
  preload: false,
});

const cairoLatinExt = localFont({
  src: './fonts/cairo-latin-ext.woff2',
  weight: '400 700',
  style: 'normal',
  display: 'swap',
  variable: '--font-cairo-latin-ext',
  preload: false,
});

export const metadata: Metadata = {
  title: 'Marketak · ماركتك',
  description: 'Marketak vendor dashboard',
  manifest: '/manifest.webmanifest',
  icons: { icon: '/icon.png', apple: '/icons/apple-touch-icon.png' },
  appleWebApp: { capable: true, title: 'ماركتك', statusBarStyle: 'default' },
  // The dashboards are an internal console, so a page that a crawler reaches
  // anyway says the same thing the header and robots.txt say. Three signals
  // because a crawler may read only one of them.
  robots: { index: false, follow: false },
};

export const viewport: Viewport = {
  width: 'device-width',
  initialScale: 1,
  themeColor: '#BE123C',
};

export default function RootLayout({ children }: { children: React.ReactNode }) {
  return (
    <html
      lang="ar"
      dir="rtl"
      className={`${cairoArabic.variable} ${cairoLatin.variable} ${cairoLatinExt.variable}`}
    >
      <body>
        <ServiceWorkerRegister />
        <LocaleProvider>
          <SessionGate>
            <VendorSessionProvider>
              <VendorGate>
                <BranchStatusProvider>{children}</BranchStatusProvider>
              </VendorGate>
            </VendorSessionProvider>
          </SessionGate>
        </LocaleProvider>
      </body>
    </html>
  );
}
