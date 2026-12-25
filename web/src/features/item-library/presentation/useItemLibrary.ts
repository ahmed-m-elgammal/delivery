'use client';

import { useCallback, useEffect, useRef, useState } from 'react';
import { libraryRepository } from '../data';
import { LibraryError } from '../data/library-repository';
import {
  cursorAfter,
  searchReady,
  type LibraryProduct,
  type LibrarySection,
} from '../domain/library';

/** How long the box waits after a keystroke before a search is sent. */
const SEARCH_PAUSE_MS = 300;

export type LibraryStatus = 'loading' | 'ready' | 'error';

export interface ItemLibraryState {
  open: boolean;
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
  openLibrary: () => void;
  closeLibrary: () => void;
  setQuery: (value: string) => void;
  chooseSection: (id: string | null) => void;
  loadMore: () => void;
  retry: () => void;
}

/**
 * The library sheet's state. Opening it starts a fresh browse (no search, no
 * shelf) so a vendor who comes back to add a second product does not land in
 * the search he typed five minutes ago. A search is sent only once three
 * letters are in the box, and a shelf is a filter that answers at once: picking
 * one is a decision, typing is not.
 */
export function useItemLibrary(): ItemLibraryState {
  const [open, setOpen] = useState(false);
  const [query, setQuery] = useState('');
  const [settled, setSettled] = useState('');
  const [sectionId, setSectionId] = useState<string | null>(null);
  const [sections, setSections] = useState<LibrarySection[]>([]);
  const [products, setProducts] = useState<LibraryProduct[]>([]);
  const [status, setStatus] = useState<LibraryStatus>('loading');
  const [more, setMore] = useState(false);
  const [loadingMore, setLoadingMore] = useState(false);
  const [notAllowed, setNotAllowed] = useState(false);
  // every first-page request carries a number, so a slow answer for a search
  // the vendor has already moved past cannot land on top of the current one
  const requestRef = useRef(0);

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
    setQuery('');
    setSettled('');
    setSectionId(null);
    setProducts([]);
    setMore(false);
    setNotAllowed(false);
    setStatus('loading');
    setOpen(true);
  }, []);

  const closeLibrary = useCallback(() => {
    requestRef.current += 1;
    setOpen(false);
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

  return {
    open,
    query,
    sectionId,
    sections,
    products,
    status,
    more,
    loadingMore,
    tooShort: query.trim() !== '' && !searchReady(query),
    notAllowed,
    openLibrary,
    closeLibrary,
    setQuery,
    chooseSection,
    loadMore,
    retry,
  };
}
