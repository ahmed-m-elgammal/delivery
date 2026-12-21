// The switch has to show which way it is set. On the admin surface a surface
// rule repaints the track with two class names, and the on state answered with
// one, so it lost: every toggle on the settings screen drew the same grey and
// on/off differed only by the knob. That screen changes checkout for every
// customer, so this keeps every scope that repaints a track repainting its on
// state too, at a weight that wins.
import assert from 'node:assert/strict';
import { test } from 'node:test';
import { readFileSync } from 'node:fs';
import { fileURLToPath } from 'node:url';

const CSS = fileURLToPath(new URL('../src/components/ui/ui.module.css', import.meta.url));

interface Rule {
  selector: string;
  body: string;
  order: number;
}

/** CSS modules' :global(...) wrapper is not part of the selector the browser matches. */
const unwrap = (selector: string): string =>
  selector.replace(/:global\(([^)]*)\)/g, '$1').replace(/\s+/g, ' ').trim();

/** Class names, attributes and pseudo-classes; the only weights these rules use. */
const specificity = (selector: string): number =>
  (selector.match(/\.[\w-]+|\[[^\]]*\]|:(?!:)[\w-]+/g) ?? []).length;

function rulesOf(css: string): Rule[] {
  const clean = css.replace(/\/\*[\s\S]*?\*\//g, '');
  return [...clean.matchAll(/([^{}]+)\{([^{}]*)\}/g)].map((match, order) => ({
    selector: unwrap(match[1] as string),
    body: (match[2] as string).trim(),
    order,
  }));
}

const background = (body: string): string | null => /(?:^|;|\s)background(?:-color)?\s*:\s*([^;]+)/.exec(body)?.[1].trim() ?? null;

test('every scope that repaints the track repaints its on state at a weight that wins', () => {
  const rules = rulesOf(readFileSync(CSS, 'utf8'));
  const tracks = rules.filter((rule) => /(?:^|[\s>+~])\.toggleTrack$/.test(rule.selector));
  assert.ok(tracks.length >= 2, 'the base track and the admin track are both declared');
  for (const track of tracks) {
    const prefix = track.selector.slice(0, track.selector.length - '.toggleTrack'.length);
    const on = rules.find(
      (rule) =>
        rule.selector === `${prefix}.toggleTrackOn` &&
        rule.order > track.order &&
        specificity(rule.selector) >= specificity(track.selector),
    );
    assert.ok(on, `no on state that beats "${track.selector}"`);
    assert.ok(background(on.body), `"${on.selector}" sets no background, so on looks like off`);
    assert.notEqual(background(on.body), background(track.body), `"${on.selector}" paints the off colour`);
  }
});
