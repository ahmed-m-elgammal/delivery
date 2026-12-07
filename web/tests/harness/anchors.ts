// Wave 1 test scaffolding: render a screen and read what a reader can click.
// The repo harness returns visible text; links need the markup, so this adds the
// one thing it leaves out: the anchors, with their href and parsed query.
import { createElement, type ReactNode } from 'react';
import { renderToStaticMarkup } from 'react-dom/server';

const { LocaleProvider } = await import('../../src/i18n/index.tsx');

export function markup(node: ReactNode, locale: 'en' | 'ar' = 'en'): string {
  return renderToStaticMarkup(
    createElement(LocaleProvider as never, { initialLocale: locale, children: node }),
  );
}

export interface Anchor {
  href: string;
  text: string;
  params: URLSearchParams;
}

export function anchors(html: string): Anchor[] {
  const found: Anchor[] = [];
  for (const match of html.matchAll(/<a\b([^>]*)>([\s\S]*?)<\/a>/g)) {
    const attrs = match[1] ?? '';
    const body = match[2] ?? '';
    // renderToStaticMarkup escapes & in attributes; a browser decodes it again
    const href = (/href="([^"]*)"/.exec(attrs)?.[1] ?? '')
      .replace(/&amp;/g, '&')
      .replace(/&lt;/g, '<')
      .replace(/&gt;/g, '>')
      .replace(/&quot;/g, '"')
      .replace(/&#x27;/g, "'");
    const text = body
      .replace(/<[^>]+>/g, ' ')
      .replace(/&[a-z#0-9]+;/gi, ' ')
      .replace(/\s+/g, ' ')
      .trim();
    const query = href.includes('?') ? href.slice(href.indexOf('?') + 1).split('#')[0] : '';
    found.push({ href, text, params: new URLSearchParams(query) });
  }
  return found;
}

/** Every value any parameter carries, so a test can ask "does this day appear anywhere in the link". */
export function paramValues(anchor: Anchor): string[] {
  const values: string[] = [];
  for (const [, value] of anchor.params) values.push(value);
  return values;
}
