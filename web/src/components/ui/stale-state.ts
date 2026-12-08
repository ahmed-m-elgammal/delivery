// The one rule for a failed refresh. Kept out of the component so it can be
// tested without a browser: a failure after the screen has loaded once keeps
// the rows up and marks them stale; a failure with nothing on screen is the
// error state; a not-allowed answer is never this one.

/** What a screen shows after a load: ready, loading, or failed. */
export interface ScreenState {
  status: 'loading' | 'error' | 'ready';
  stale: boolean;
}

/** Why a load failed, as far as this rule cares. */
export type LoadFailure = 'failed' | 'notAllowed';

/** A load or refresh that failed, told whether anything is already on screen. */
export function afterFailure(loaded: boolean, failure: LoadFailure = 'failed'): ScreenState {
  // A signed-out or not-allowed answer is never "what's below may be old": the
  // session ended, and the screen has to say that instead of hinting at a refresh.
  if (failure === 'notAllowed') return { status: 'error', stale: false };
  return loaded ? { status: 'ready', stale: true } : { status: 'error', stale: false };
}

/** Whether the server refused for want of a session or a permission (401/42501). */
export function isNotAllowed(error: unknown): boolean {
  const code = (error as { code?: unknown } | null)?.code;
  return code === '42501';
}

/** What a screen renders: the banner never stands in for the rows. */
export type ScreenBody = 'loading' | 'error' | 'rows';

export function screenBody(state: ScreenState): ScreenBody {
  if (state.status === 'error') return 'error';
  if (state.status === 'loading') return 'loading';
  return 'rows';
}
