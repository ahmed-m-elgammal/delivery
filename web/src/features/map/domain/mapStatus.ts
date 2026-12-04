export type MapStatus = 'loading' | 'ready' | 'error';

export interface MapFacts {
  /** The map reports idle: nothing more is being fetched or drawn. */
  idle: boolean;
  /** The tile source (our PMTiles file) has been read. */
  sourceLoaded: boolean;
  /** The tile source or one of its tiles failed to load. */
  sourceFailed: boolean;
  /** The wait for the first draw ran out. */
  timedOut: boolean;
}

/** Seconds the first draw may take on a poor connection before the map says it failed. */
export const LOAD_TIMEOUT_MS = 20000;

/**
 * "Ready" means the map file was really read, not that the engine went quiet:
 * a blocked or missing file also goes idle, and must show the error and retry
 * instead of a grey rectangle.
 */
export function mapStatusFrom(facts: MapFacts): MapStatus {
  if (facts.sourceFailed) return 'error';
  if (facts.idle && facts.sourceLoaded) return 'ready';
  return facts.timedOut ? 'error' : 'loading';
}
