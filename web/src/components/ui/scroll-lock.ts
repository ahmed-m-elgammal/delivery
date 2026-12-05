// Pinning the page behind an overlay, kept out of the component so the rule can
// be tested without a browser. `overflow: hidden` alone is not a scroll lock on
// iOS Safari, so the body is pinned at the offset the page sat at, and the
// offset is put back when the overlay is released without navigating.

export interface ScrollLockWindow {
  scrollY: number;
  scrollTo: (x: number, y: number) => void;
}

/** The five declarations this pins, named so a real CSSStyleDeclaration fits. */
interface PinnedStyle {
  overflow?: string;
  position?: string;
  top?: string;
  width?: string;
}

interface StyledElement {
  style: PinnedStyle;
}

export interface ScrollLockDocument {
  documentElement: StyledElement;
  body: StyledElement;
}

export interface ScrollLock {
  /** The offset the page sat at when it was pinned. */
  offset: number;
  /**
   * Put the styles back, and the offset too when `restore` is true. The caller
   * decides: a close restores, an unmount on the way to another page does not,
   * because the next page has to start at the top.
   */
  release: (restore: boolean) => void;
}

export function pinPage(win: ScrollLockWindow, doc: ScrollLockDocument): ScrollLock {
  const offset = win.scrollY;
  const html = doc.documentElement.style;
  const body = doc.body.style;
  const previous = {
    htmlOverflow: html.overflow ?? '',
    bodyOverflow: body.overflow ?? '',
    bodyPosition: body.position ?? '',
    bodyTop: body.top ?? '',
    bodyWidth: body.width ?? '',
  };

  html.overflow = 'hidden';
  body.overflow = 'hidden';
  body.position = 'fixed';
  body.top = `-${offset}px`;
  body.width = '100%';

  return {
    offset,
    release(restore: boolean) {
      html.overflow = previous.htmlOverflow;
      body.overflow = previous.bodyOverflow;
      body.position = previous.bodyPosition;
      body.top = previous.bodyTop;
      body.width = previous.bodyWidth;
      if (restore) win.scrollTo(0, offset);
    },
  };
}
