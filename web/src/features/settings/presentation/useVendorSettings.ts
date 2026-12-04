'use client';

import { useEffect, useState } from 'react';
import { vendorSettingsRepository } from '../data/vendor-settings-repository';
import { vendorSettings, type VendorSettings } from '../domain/vendor-settings';

/**
 * The vendor screens' settings, read once on mount. The documented defaults
 * render first, so a screen never waits on this read and never shows a blank
 * timer while it runs.
 */
export function useVendorSettings(): VendorSettings {
  const [settings, setSettings] = useState<VendorSettings>(vendorSettings);

  useEffect(() => {
    let cancelled = false;
    void vendorSettingsRepository.load().then((loaded) => {
      if (!cancelled) setSettings(loaded);
    });
    return () => {
      cancelled = true;
    };
  }, []);

  return settings;
}
