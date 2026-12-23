'use client';

// The one way a password leaves the screen: a copy button, so an admin handing
// it over does not have to retype sixteen characters he did not choose. The
// label says what happened, and it goes back on the next render of the sheet.
import { useState } from 'react';
import { Button } from '@/components/ui/Button';
import { useI18n } from '@/i18n';

export function CopyValue({ value }: { value: string }) {
  const { t } = useI18n();
  const [copied, setCopied] = useState(false);

  const copy = async () => {
    try {
      await navigator.clipboard.writeText(value);
      setCopied(true);
    } catch {
      // a browser that refuses the clipboard leaves the text on screen, which is
      // how it was handed over before there was a button
      setCopied(false);
    }
  };

  return (
    <Button type="button" variant="quiet" onClick={copy}>
      {t(copied ? 'admin.vendors.login.copied' : 'admin.vendors.login.copy')}
    </Button>
  );
}
