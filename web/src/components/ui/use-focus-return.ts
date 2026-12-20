'use client';

// An overlay that takes focus owes the keyboard user their place back. Without
// this, closing a sheet drops focus on the body and the next Tab starts at the
// top of the document, so a vendor who opened row nine of a list has to walk
// back to it. Shared by every sheet and menu that moves focus on open.
import { useEffect, useRef } from 'react';

/**
 * Remembers the control that had focus when `active` went true and puts focus
 * back on it when `active` goes false, or when the component unmounts while
 * still active (a sheet that is mounted only while open).
 *
 * Call it before the effect that moves focus into the overlay: effects run in
 * the order they are declared, so the opener is still the active element when
 * this one reads it.
 */
export function useFocusReturn(active: boolean): void {
  const openerRef = useRef<HTMLElement | null>(null);

  useEffect(() => {
    if (!active) return undefined;
    // The body is not a control: it is what the browser reports when nothing is
    // focused, and focusing it back would only move focus nowhere.
    const current = document.activeElement;
    openerRef.current = current instanceof HTMLElement && current !== document.body ? current : null;
    return () => {
      const opener = openerRef.current;
      openerRef.current = null;
      // The control can be gone by the time the overlay closes, for example a
      // row removed while its sheet was open.
      if (opener?.isConnected) opener.focus();
    };
  }, [active]);
}
