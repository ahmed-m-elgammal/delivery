// Render a screen the way a phone would, without a browser: the real component,
// the real dictionaries, one language. The text it returns is what a reader
// sees, so a test can assert a sentence instead of a function's return value.
import { createElement, type ReactNode } from 'react';
import { renderToStaticMarkup } from 'react-dom/server';
import { LocaleProvider } from '@/i18n';
import type { Locale } from '@/i18n/locale-choice';

const ENTITIES: Record<string, string> = {
  '&amp;': '&',
  '&lt;': '<',
  '&gt;': '>',
  '&quot;': '"',
  '&#x27;': "'",
  '&#39;': "'",
  '&nbsp;': ' ',
};

/** Markup in, the visible words out: tags dropped, entities decoded, spaces run together. */
export function textOf(html: string): string {
  return html
    .replace(/<[^>]+>/g, ' ')
    .replace(/&[a-z#0-9]+;/gi, (entity) => ENTITIES[entity] ?? entity)
    .replace(/\s+/g, ' ')
    .trim();
}

/** What a reader sees on this screen, in this language. */
export function renderScreen(node: ReactNode, locale: Locale = 'ar'): string {
  return textOf(renderToStaticMarkup(createElement(LocaleProvider, { initialLocale: locale, children: node })));
}
