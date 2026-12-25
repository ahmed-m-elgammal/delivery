'use client';

import { useCallback, useEffect, useRef, useState } from 'react';
import { parsePricePiasters } from '@/features/menu-import/domain/importRows';
import { libraryRepository } from '../data';
import { LibraryError, type LibraryFailure } from '../data/library-repository';
import {
  cursorAfter,
  searchReady,
  type LibraryProduct,
  type LibrarySection,
} from '../domain/library';

/** How long the box waits after a keystroke before a search is sent. */
const SEARCH_PAUSE_MS = 300;

export type LibraryStatus = 'loading' | 'ready' | 'error';

/** What the add can come to, said on the card that carried it. */
export type LibraryAddProblem = 'priceBad' | 'alreadyPending' | 'retired' | 'unknown' | 'notAllowed' | 'failed';

function problemFor(failure: LibraryFailure): LibraryAddProblem {
  return failure;
}

export interface ItemLibraryState {
  open: boolean;
  /**
   * Whether this database has the library at all (see LibraryRepository.probe).
   * False hides the entry: a dashboard deployed ahead of its database must not
   * offer a door that opens on an error.
   */
  available: boolean;
  query: string;
  sectionId: string | null;
  sections: LibrarySection[];
  products: LibraryProduct[];
  /** 'loading' means nothing is on screen yet; a later page keeps the rows it has. */
  status: LibraryStatus;
  /** A full page may have another behind it. */
  more: boolean;
  loadingMore: boolean;
  /** One or two letters are typed: nothing is sent, and the sheet says why. */
  tooShort: boolean;
  /** The refusal a vendor can do nothing about, said plainly instead of as an empty list. */
  notAllowed: boolean;
  /** The product whose price field is open, by code, or null. */
  adding: string | null;
  price: string;
  addBusy: boolean;
  /** The last add's refusal, said on the card that carried it. */
  addProblem: LibraryAddProblem | null;
  /** The codes this session sent for approval, so their cards say so. */
  queued: string[];
  /**
   * The item waiting for a picture, or null while the sheet is adding products.
   * The same sheet serves both: a shop that wants a product and a shop that only
   * wants the picture are looking at the same library.
   */
  photoFor: string | null;
  openLibrary: () => void;
  /** Opens the sheet to pick a picture for one item; the key comes back here. */
  openForPhoto: (itemId: string, onPicked: (photoKey: string) => void) => void;
  /** Takes this product's picture for the item that asked for one. */
  pickPhoto: (product: LibraryProduct) => void;
  closeLibrary: () => void;
  setQuery: (value: string) => void;
  chooseSection: (id: string | null) => void;
  loadMore: () => void;
  retry: () => void;
  beginAdd: (code: string) => void;
  cancelAdd: () => void;
  setPrice: (value: string) => void;
  submitAdd: () => void;
}

/**
 * The library sheet's state. Opening it starts a fresh browse (no search, no
 * shelf) so a vendor who comes back to add a second product does not land in
 * the search he typed five minutes ago. A search is sent only once three
 * letters are in the box, and a shelf is a filter that answers at once: picking
 * one is a decision, typing is not.
 */
export function useItemLibrary(vendorId: string | null): ItemLibraryState {
  const [open, setOpen] = useState(false);
  const [available, setAvailable] = useState(true);
  const [query, setQuery] = useState('');
  const [settled, setSettled] = useState('');
  const [sectionId, setSectionId] = useState<string | null>(null);
  const [sections, setSections] = useState<LibrarySection[]>([]);
  const [products, setProducts] = useState<LibraryProduct[]>([]);
  const [status, setStatus] = useState<LibraryStatus>('loading');
  const [more, setMore] = useState(false);
  const [loadingMore, setLoadingMore] = useState(false);
  const [notAllowed, setNotAllowed] = useState(false);
  const [adding, setAdding] = useState<string | null>(null);
  const [price, setPrice] = useState('');
  const [addBusy, setAddBusy] = useState(false);
  const [addProblem, setAddProblem] = useState<LibraryAddProblem | null>(null);
  const [queued, setQueued] = useState<string[]>([]);
  const [photoFor, setPhotoFor] = useState<string | null>(null);
  const pickedRef = useRef<((photoKey: string) => void) | null>(null);
  // every first-page request carries a number, so a slow answer for a search
  // the vendor has already moved past cannot land on top of the current one
  const requestRef = useRef(0);

  // asked once, when the board mounts: the entry is drawn or not drawn long
  // before anyone opens the sheet
  useEffect(() => {
    let live = true;
    libraryRepository
      .probe()
      .then((there) => {
        if (live) setAvailable(there);
      })
      .catch(() => {
        // a probe that could not be answered is not an absence: leave the entry
      });
    return () => {
      live = false;
    };
  }, []);

  useEffect(() => {
    if (!open) return undefined;
    const id = setTimeout(() => setSettled(query), SEARCH_PAUSE_MS);
    return () => clearTimeout(id);
  }, [open, query]);

  const loadSections = useCallback(() => {
    libraryRepository
      .sections()
      .then(setSections)
      .catch((error: unknown) => {
        if (error instanceof LibraryError && error.code === 'notAllowed') setNotAllowed(true);
      });
  }, []);

  const loadFirstPage = useCallback(() => {
    const typed = settled.trim();
    if (typed !== '' && !searchReady(typed)) return;
    const id = ++requestRef.current;
    setStatus((current) => (current === 'ready' ? current : 'loading'));
    libraryRepository
      .page({ query: typed, sectionId, cursor: null })
      .then((page) => {
        if (id !== requestRef.current) return;
        setProducts(page.products);
        setMore(page.more);
        setStatus('ready');
        setNotAllowed(false);
      })
      .catch((error: unknown) => {
        if (id !== requestRef.current) return;
        setNotAllowed(error instanceof LibraryError && error.code === 'notAllowed');
        setStatus('error');
      });
  }, [sectionId, settled]);

  useEffect(() => {
    if (!open) return;
    loadSections();
  }, [open, loadSections]);

  useEffect(() => {
    if (!open) return;
    loadFirstPage();
  }, [open, loadFirstPage]);

  const openLibrary = useCallback(() => {
    setPhotoFor(null);
    pickedRef.current = null;
    setQuery('');
    setSettled('');
    setSectionId(null);
    setProducts([]);
    setMore(false);
    setNotAllowed(false);
    setAdding(null);
    setPrice('');
    setAddProblem(null);
    setStatus('loading');
    setOpen(true);
  }, []);

  const closeLibrary = useCallback(() => {
    requestRef.current += 1;
    setOpen(false);
    setPhotoFor(null);
    pickedRef.current = null;
  }, []);

  const openForPhoto = useCallback((itemId: string, onPicked: (photoKey: string) => void) => {
    // the same fresh browse the add opens with: no search, no shelf, nothing
    // carried over from the last product someone looked for
    setQuery('');
    setSettled('');
    setSectionId(null);
    setProducts([]);
    setMore(false);
    setNotAllowed(false);
    setAdding(null);
    setPrice('');
    setAddProblem(null);
    setStatus('loading');
    pickedRef.current = onPicked;
    setPhotoFor(itemId);
    setOpen(true);
  }, []);

  const pickPhoto = useCallback((product: LibraryProduct) => {
    if (product.photoKey === '') return;
    const picked = pickedRef.current;
    requestRef.current += 1;
    setOpen(false);
    setPhotoFor(null);
    pickedRef.current = null;
    if (picked) picked(product.photoKey);
  }, []);

  const chooseSection = useCallback((id: string | null) => {
    setSectionId(id);
    // A shelf picked while the box holds one or two letters shows that shelf,
    // and the box keeps its letters with the hint under them: the letters are
    // not a search yet, and a shelf whose answer never arrived would sit on
    // "loading" for as long as the short word stayed in the box.
    setSettled((current) => (current.trim() !== '' && !searchReady(current) ? '' : current));
    setStatus('loading');
  }, []);

  const loadMore = useCallback(() => {
    const cursor = cursorAfter(products);
    if (cursor === null || loadingMore) return;
    setLoadingMore(true);
    libraryRepository
      .page({ query: settled.trim(), sectionId, cursor })
      .then((page) => {
        setProducts((current) => [...current, ...page.products]);
        setMore(page.more);
      })
      .catch(() => {
        // the rows already on screen stay, and the button stays to be pressed again
        setMore(true);
      })
      .finally(() => setLoadingMore(false));
  }, [loadingMore, products, sectionId, settled]);

  const retry = useCallback(() => {
    setStatus('loading');
    loadFirstPage();
  }, [loadFirstPage]);

  const beginAdd = useCallback((code: string) => {
    setAdding(code);
    setPrice('');
    setAddProblem(null);
  }, []);

  const cancelAdd = useCallback(() => {
    setAdding(null);
    setPrice('');
    setAddProblem(null);
  }, []);

  const submitAdd = useCallback(() => {
    if (adding === null || addBusy || vendorId === null) return;
    const piasters = parsePricePiasters(price);
    if (piasters === null) {
      setAddProblem('priceBad');
      return;
    }
    const code = adding;
    setAddBusy(true);
    libraryRepository
      .add(vendorId, code, piasters)
      .then(() => {
        setQueued((current) => (current.includes(code) ? current : [...current, code]));
        setAdding(null);
        setPrice('');
        setAddProblem(null);
      })
      .catch((error: unknown) => {
        setAddProblem(error instanceof LibraryError ? problemFor(error.code) : 'failed');
      })
      .finally(() => setAddBusy(false));
  }, [addBusy, adding, price, vendorId]);

  return {
    open,
    available,
    query,
    sectionId,
    sections,
    products,
    status,
    more,
    loadingMore,
    tooShort: query.trim() !== '' && !searchReady(query),
    notAllowed,
    photoFor,
    openLibrary,
    openForPhoto,
    pickPhoto,
    closeLibrary,
    setQuery,
    chooseSection,
    loadMore,
    retry,
    adding,
    price,
    addBusy,
    addProblem,
    queued,
    beginAdd,
    cancelAdd,
    setPrice,
    submitAdd,
  };
}
