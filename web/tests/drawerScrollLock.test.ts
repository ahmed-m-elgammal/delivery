import assert from 'node:assert/strict';
import { test } from 'node:test';
import { pinPage } from '../src/components/ui/scroll-lock.ts';

/** A page as far as the lock is concerned: an offset and somewhere to scroll to. */
function fakePage(offset: number) {
  const scrolled: Array<[number, number]> = [];
  const win = { scrollY: offset, scrollTo: (x: number, y: number) => void scrolled.push([x, y]) };
  const doc = { documentElement: { style: {} as Record<string, string> }, body: { style: {} as Record<string, string> } };
  return { win, doc, scrolled };
}

test('closing the drawer with Escape puts the vendor back where they were', () => {
  const { win, doc, scrolled } = fakePage(600);
  const lock = pinPage(win, doc);

  assert.equal(doc.body.style.position, 'fixed', 'the body is pinned');
  assert.equal(doc.body.style.top, '-600px', 'at the offset it sat at');
  assert.equal(doc.documentElement.style.overflow, 'hidden', 'and the page cannot scroll behind it');

  lock.release(true);

  assert.deepEqual(scrolled, [[0, 600]], 'the offset is put back exactly once');
  assert.equal(doc.body.style.position, '', 'the body is static again');
  assert.equal(doc.body.style.top, '', 'with no offset left on it');
  assert.equal(doc.documentElement.style.overflow, '', 'and the page can scroll');
});

test('closing it with the close button takes the same path, and restores the same offset', () => {
  const { win, doc, scrolled } = fakePage(1234);
  const lock = pinPage(win, doc);
  lock.release(true);

  assert.deepEqual(scrolled, [[0, 1234]], 'a different offset is restored just as exactly');
});

test('leaving for another page restores the styles and does not drag the next page down', () => {
  const { win, doc, scrolled } = fakePage(600);
  const lock = pinPage(win, doc);
  lock.release(false);

  assert.deepEqual(scrolled, [], 'no restore on the way out');
  assert.equal(doc.body.style.position, '', 'but the styles are still put back');
  assert.equal(doc.documentElement.style.overflow, '');
});
