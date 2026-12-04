'use client';

import { useEffect, useMemo, useState } from 'react';
import { DEFAULT_COUNT, demoVendors, previewCount } from '../domain/demoVendors';
import { useNearestVendors } from './useNearestVendors';
import { usePinPicker } from './usePinPicker';

export function useMapPreview() {
  const picker = usePinPicker();
  const [count, setCount] = useState(DEFAULT_COUNT);
  // read after mount so the exported page and the first client render match
  useEffect(() => setCount(previewCount(window.location.search)), []);
  const vendors = useMemo(() => demoVendors(count), [count]);
  const rows = useNearestVendors(vendors, picker.pin);
  return { picker, vendors, rows };
}
