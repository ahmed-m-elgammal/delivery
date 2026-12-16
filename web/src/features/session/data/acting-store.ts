// The store the dashboard is acting for, in one place.
//
// The session provider owns the choice and writes it here; the gateways and the
// import read it when they talk to the server, which is how every store-scoped
// call carries the same store the screens are showing. The server checks the id
// against the caller's own memberships, so this value is a choice and never a
// permission.
//
// It is kept in memory as well as in localStorage: a read on a fresh page happens
// before the provider has loaded, and a store from the previous visit is not
// trusted until the memberships have been read back and agree with it.

const STORAGE_KEY = 'marketak.actingStore';

let current: string | null = null;

export function setActingStoreId(id: string | null): void {
  current = id;
}

/** The store the screens are showing, or null before the session has resolved one. */
export function actingStoreId(): string | null {
  return current;
}

/** The choice from the last visit. Only a hint until the memberships confirm it. */
export function readStoredStoreId(): string | null {
  if (typeof window === 'undefined') return null;
  try {
    return window.localStorage.getItem(STORAGE_KEY);
  } catch {
    return null;
  }
}

export function writeStoredStoreId(id: string | null): void {
  if (typeof window === 'undefined') return;
  try {
    if (id === null) window.localStorage.removeItem(STORAGE_KEY);
    else window.localStorage.setItem(STORAGE_KEY, id);
  } catch {
    // a browser with storage turned off still works for this visit
  }
}
