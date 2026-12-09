'use client';

import { useCallback, useEffect, useRef, useState } from 'react';
import { canDrag, resolveDrop, type DropTarget } from '../domain/board';
import type { MenuCategory, MenuItem } from '@/features/menu/domain/menu';

/** A press shorter than this is a tap: the card opens its sheet instead. */
const LONG_PRESS_MS = 350;
/** Movement past this before the press completes is a scroll, not a drag. */
const SCROLL_TOLERANCE_PX = 8;

export interface DragState {
  item: MenuItem;
  x: number;
  y: number;
  over: DropTarget | null;
}

/** What a released press means, already resolved against the live menu. */
export type DropDecision =
  | { kind: 'move'; item: MenuItem; to: MenuCategory }
  | { kind: 'archive'; item: MenuItem }
  | { kind: 'alreadyPending' }
  | { kind: 'nothing' };

export interface BoardDrag {
  drag: DragState | null;
  startPress: (item: MenuItem, event: React.PointerEvent) => void;
  pressMove: (event: React.PointerEvent) => void;
  pressEnd: (event: React.PointerEvent) => void;
  cancelDrag: () => void;
}

interface Options {
  categories: MenuCategory[];
  /** A search is on screen, so the sections are not the whole menu: no dragging. */
  blocked: boolean;
  /** A card was lifted off the board. */
  onPickUp: () => void;
  /** A press ended without moving anything. */
  onTap: () => void;
  onDecision: (decision: DropDecision) => void;
}

/**
 * The press that becomes a drag. Pointer events only, so a finger and a mouse
 * take the same path: on touch a finger must hold still for a moment before the
 * card lifts, and any scroll before then cancels it.
 */
export function useBoardDrag({ categories, blocked, onPickUp, onTap, onDecision }: Options): BoardDrag {
  const [drag, setDrag] = useState<DragState | null>(null);
  // the live pointer position, so the edge scroll can run while the finger is still
  const pos = useRef<{ x: number; y: number }>({ x: 0, y: 0 });
  const press = useRef<{
    item: MenuItem;
    x: number;
    y: number;
    active: boolean;
    timer: ReturnType<typeof setTimeout> | null;
  } | null>(null);

  const clearPress = useCallback(() => {
    if (press.current?.timer) clearTimeout(press.current.timer);
    press.current = null;
  }, []);

  const beginDrag = useCallback(
    (item: MenuItem, x: number, y: number) => {
      onPickUp();
      setDrag({ item, x, y, over: null });
      // a short buzz is the "it is yours now" signal on a phone
      if (typeof navigator !== 'undefined' && 'vibrate' in navigator) navigator.vibrate?.(10);
    },
    [onPickUp],
  );

  const startPress = useCallback(
    (item: MenuItem, event: React.PointerEvent) => {
      if (blocked || !canDrag(item)) return;
      event.preventDefault();
      // the handle keeps the pointer: moves and the release still arrive after
      // the finger has left the card
      (event.currentTarget as HTMLElement).setPointerCapture?.(event.pointerId);
      press.current = { item, x: event.clientX, y: event.clientY, active: false, timer: null };
      const start = press.current;
      if (event.pointerType === 'touch') {
        // a finger must hold still first: until then a vertical move is a scroll
        start.timer = setTimeout(() => {
          if (press.current === start) beginDrag(item, start.x, start.y);
        }, LONG_PRESS_MS);
      } else {
        beginDrag(item, event.clientX, event.clientY);
      }
    },
    [beginDrag, blocked],
  );

  const targetAt = useCallback((x: number, y: number): DropTarget | null => {
    const element = document.elementFromPoint(x, y);
    const zone = element?.closest<HTMLElement>('[data-drop-category]');
    const categoryId = zone?.dataset.dropCategory;
    return categoryId ? { kind: 'section', categoryId } : null;
  }, []);

  const pressMove = useCallback(
    (event: React.PointerEvent) => {
      const current = press.current;
      if (!current) return;
      if (!drag) {
        const moved = Math.abs(event.clientX - current.x) + Math.abs(event.clientY - current.y);
        if (moved > SCROLL_TOLERANCE_PX) {
          clearPress();
          return;
        }
        if (current.timer === null) beginDrag(current.item, event.clientX, event.clientY);
        return;
      }
      pos.current = { x: event.clientX, y: event.clientY };
      setDrag({
        item: drag.item,
        x: event.clientX,
        y: event.clientY,
        over: targetAt(event.clientX, event.clientY),
      });
    },
    [beginDrag, clearPress, drag, targetAt],
  );

  const pressEnd = useCallback(
    (event: React.PointerEvent) => {
      const current = press.current;
      clearPress();
      if (!drag) {
        if (current) onTap();
        return;
      }
      const over = targetAt(event.clientX, event.clientY);
      const decision = resolveDrop(drag.item, over, categories);
      setDrag(null);
      if (decision.kind === 'move') onDecision({ kind: 'move', item: decision.item, to: decision.to });
      else if (decision.kind === 'archive') onDecision({ kind: 'archive', item: decision.item });
      else if (decision.kind === 'blocked' && decision.reason === 'pending')
        onDecision({ kind: 'alreadyPending' });
      else if (decision.kind === 'none') onDecision({ kind: 'nothing' });
    },
    [categories, clearPress, drag, onDecision, onTap, targetAt],
  );

  const cancelDrag = useCallback(() => {
    clearPress();
    setDrag(null);
  }, [clearPress]);

  // While a card is held, the page must still reach the sections below the
  // fold: the finger is busy holding, so the page scrolls itself when the
  // pointer comes near the top or bottom edge.
  useEffect(() => {
    if (!drag) return;
    const scrollers = [...document.querySelectorAll<HTMLElement>('body, body *')].filter((element) => {
      const style = getComputedStyle(element);
      return (
        element.scrollHeight > element.clientHeight + 24 &&
        (style.overflowY === 'auto' || style.overflowY === 'scroll')
      );
    });
    const margin = 96;
    const step = 14;
    let frame = 0;
    const tick = () => {
      const { y } = pos.current;
      const height = window.innerHeight;
      const delta = y > height - margin ? step : y < margin ? -step : 0;
      if (delta !== 0) {
        for (const element of scrollers) element.scrollTop += delta;
        window.scrollBy(0, delta);
      }
      frame = requestAnimationFrame(tick);
    };
    frame = requestAnimationFrame(tick);
    return () => cancelAnimationFrame(frame);
  }, [drag]);

  // while a drag is live, a non-passive touchmove keeps the page still
  useEffect(() => {
    if (!drag) return;
    const stop = (event: TouchEvent) => event.preventDefault();
    window.addEventListener('touchmove', stop, { passive: false });
    const onKey = (event: KeyboardEvent) => {
      if (event.key === 'Escape') cancelDrag();
    };
    window.addEventListener('keydown', onKey);
    return () => {
      window.removeEventListener('touchmove', stop);
      window.removeEventListener('keydown', onKey);
    };
  }, [drag, cancelDrag]);

  return { drag, startPress, pressMove, pressEnd, cancelDrag };
}
