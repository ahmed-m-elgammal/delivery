'use client';

// The signature detail of this console: a hairline with a round node at every
// stop, used only where something moves from one party to the next, like the
// money on its way out or the stages an order passes through. It is not a
// divider and not decoration, so it appears nowhere else.
import { BidiText } from '@/components/ui/BidiText';
import layout from './layout.module.css';

export interface RouteStop {
  id: string;
  label: string;
  /** Already formatted for the locale: the stop never builds a number. */
  value: string;
  note?: string;
  /** The stop the reader is meant to land on gets the brand node. */
  lead?: boolean;
}

export function Route({
  stops,
  orientation = 'vertical',
  label,
}: {
  stops: RouteStop[];
  orientation?: 'vertical' | 'horizontal';
  /** The accessible name of the sequence, when the stops alone would not say it. */
  label?: string;
}) {
  const direction = orientation === 'vertical' ? layout.routeVertical : layout.routeHorizontal;
  return (
    <ol className={`${layout.route} ${direction}`} aria-label={label}>
      {stops.map((stop) => (
        <li
          key={stop.id}
          className={stop.lead ? `${layout.routeStop} ${layout.routeStopLead}` : layout.routeStop}
        >
          <span className={layout.routeNode} aria-hidden="true" />
          <span className={layout.routeText}>
            <span className={layout.routeLabel}>{stop.label}</span>
            <span className={layout.routeValue}>{stop.value}</span>
            {stop.note ? (
              <BidiText className={layout.routeNote}>{stop.note}</BidiText>
            ) : null}
          </span>
        </li>
      ))}
    </ol>
  );
}
