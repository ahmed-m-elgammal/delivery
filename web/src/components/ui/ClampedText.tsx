'use client';

import { useCallback, useEffect, useRef, useState } from 'react';
import type { ReactNode } from 'react';

import { BidiText } from './BidiText';

/**
 * A run of free text that the stylesheet clamps to a couple of lines, opened by
 * tapping it.
 *
 * The clamp is CSS, so the words are always in the page; on a phone there is no
 * hover, so a `title` tooltip alone leaves the tail of a long note unreachable.
 * A tap opens the rest in place and a second tap puts it back, which keeps the
 * card's height (the reason the clamp exists) while leaving the customer's
 * words one gesture away. `title` stays for a desktop mouse.
 *
 * It only becomes a control when the text is actually clamped: a short note is
 * drawn plain, so a screen reader is not told there is something to open when
 * there is not. The check re-runs on resize, because the same note clamps on a
 * phone and not on a wide board.
 */
export function ClampedText({
  children,
  className,
}: {
  children: ReactNode;
  className?: string;
}) {
  const ref = useRef<HTMLSpanElement>(null);
  const [expanded, setExpanded] = useState(false);
  const [clamped, setClamped] = useState(false);

  const measure = useCallback(() => {
    const element = ref.current;
    if (!element) return;
    // while open the element is taller than its box by design, so the question
    // is only asked of the clamped state
    if (expanded) return;
    setClamped(element.scrollHeight > element.clientHeight + 1);
  }, [expanded]);

  useEffect(() => {
    measure();
    if (typeof window === 'undefined') return;
    window.addEventListener('resize', measure);
    return () => window.removeEventListener('resize', measure);
  }, [measure, children]);

  const toggle = useCallback(() => {
    if (!clamped && !expanded) return;
    setExpanded((open) => !open);
  }, [clamped, expanded]);

  return (
    <BidiText
      ref={ref}
      className={className}
      title={typeof children === 'string' ? children : undefined}
      data-expanded={clamped ? (expanded ? 'true' : 'false') : undefined}
      role={clamped ? 'button' : undefined}
      tabIndex={clamped ? 0 : undefined}
      aria-expanded={clamped ? expanded : undefined}
      onClick={toggle}
      onKeyDown={(event) => {
        if (event.key !== 'Enter' && event.key !== ' ') return;
        event.preventDefault();
        toggle();
      }}
    >
      {children}
    </BidiText>
  );
}
