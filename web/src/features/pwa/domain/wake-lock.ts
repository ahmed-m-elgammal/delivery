// Keeps the screen on while the live orders screen is open, so a tablet
// does not sleep and miss an order. The browser drops the lock whenever the
// page is hidden, so it is asked for again when the page comes back.

export interface WakeLockSentinelLike {
  release(): Promise<void>;
  addEventListener(type: 'release', listener: () => void): void;
}

export interface WakeLockEnv {
  wakeLock?: { request(type: 'screen'): Promise<WakeLockSentinelLike> };
  visibilityState: () => 'visible' | 'hidden';
  onVisibilityChange: (listener: () => void) => () => void;
}

export interface WakeLockController {
  /** Starts asking for the lock. Safe to call again. */
  start(): void;
  /** Gives the lock back and stops asking. */
  stop(): Promise<void>;
  /** True while a lock is held. */
  held(): boolean;
}

export function createWakeLock(env: WakeLockEnv, onChange: (held: boolean) => void = () => undefined): WakeLockController {
  let wanted = false;
  let sentinel: WakeLockSentinelLike | null = null;
  let pending = false;
  let stopWatching: (() => void) | null = null;

  const acquire = async () => {
    if (!wanted || sentinel || pending || !env.wakeLock || env.visibilityState() !== 'visible') return;
    pending = true;
    try {
      const lock = await env.wakeLock.request('screen');
      if (!wanted) {
        await lock.release();
        return;
      }
      sentinel = lock;
      lock.addEventListener('release', () => {
        if (sentinel === lock) {
          sentinel = null;
          onChange(false);
        }
      });
      onChange(true);
    } catch {
      // refused (battery saver, no permission): the screen just sleeps as usual
    } finally {
      pending = false;
    }
  };

  return {
    start() {
      wanted = true;
      if (!stopWatching) stopWatching = env.onVisibilityChange(() => void acquire());
      void acquire();
    },
    async stop() {
      wanted = false;
      stopWatching?.();
      stopWatching = null;
      const lock = sentinel;
      sentinel = null;
      if (lock) {
        onChange(false);
        try {
          await lock.release();
        } catch {
          // already released
        }
      }
    },
    held: () => sentinel !== null,
  };
}
