import assert from 'node:assert/strict';
import { readdirSync, readFileSync } from 'node:fs';
import { join } from 'node:path';
import { test } from 'node:test';

/**
 * The console's Arabic type scale is the console's. Arabic reads smaller than
 * Latin and needs more leading, and that was decided for the admin dashboard
 * (Ali, 15 Dec). If it ever leaks into a plain `[dir='rtl']` rule it changes
 * every vendor screen in Arabic, which is outside this branch's scope and
 * would not be caught by any screen test.
 */
const STYLES = join(process.cwd(), 'src');
const TOKENS = join(STYLES, 'theme', 'tokens.css');
const ADMIN_ONLY = "data-surface='admin'";

/** Every `selector { ... }` block in a stylesheet, ignoring at-rule wrappers. */
function blocks(css: string): Array<{ selector: string; body: string }> {
  const out: Array<{ selector: string; body: string }> = [];
  const stripped = css
    .replace(/\/\*[\s\S]*?\*\//g, '')
    .replace(/@(import|charset)[^;]*;/g, '');
  for (const match of stripped.matchAll(/([^{}]+)\{([^{}]*)\}/g)) {
    const selector = (match[1] ?? '').trim();
    const body = match[2] ?? '';
    if (selector && !selector.startsWith('@')) out.push({ selector, body });
  }
  return out;
}

const tokens = readFileSync(TOKENS, 'utf8');

test('the Arabic scale lives only under the admin surface', () => {
  const arabicScale = blocks(tokens).filter((block) =>
    /--text-body:\s*15px|--leading-body:\s*var\(--leading-arabic\)/.test(block.body),
  );
  assert.ok(arabicScale.length > 0, 'the Arabic scale is still declared somewhere');
  for (const block of arabicScale) {
    assert.ok(
      block.selector.includes(ADMIN_ONLY),
      `Arabic scale declared outside the console: ${block.selector}`,
    );
  }
});

test('no bare [dir=rtl] rule sets a type size or a tracking value', () => {
  const offenders: string[] = [];
  for (const file of readdirSync(join(STYLES), { recursive: true, encoding: 'utf8' })) {
    if (!file.endsWith('.css')) continue;
    const css = readFileSync(join(STYLES, file), 'utf8');
    for (const block of blocks(css)) {
      if (!block.selector.includes("dir='rtl'")) continue;
      if (block.selector.includes(ADMIN_ONLY)) continue;
      if (/--text-|--leading-|--letter-spacing-/.test(block.body)) {
        offenders.push(`${file}: ${block.selector}`);
      }
    }
  }
  assert.deepEqual(offenders, [], 'a vendor-visible rtl rule changes the type scale');
});

test('the vendor root keeps its own sizes and weights', () => {
  const root = blocks(tokens).find((block) => block.selector === ':root');
  assert.ok(root, ':root exists');
  assert.match(root.body, /--text-body:\s*14px/);
  assert.match(root.body, /--text-caption:\s*12px/);
  assert.match(root.body, /--weight-bold:\s*700/);
  assert.match(root.body, /--letter-spacing-caps:\s*0\.08em/);
  assert.match(root.body, /--duration-fast:\s*120ms/);
});
