'use client';

import Link from 'next/link';
import { useEffect, useRef, useState } from 'react';
import { Button } from '@/components/ui/Button';
import { LinkButton } from '@/components/ui/LinkButton';
import { useFocusReturn } from '@/components/ui/use-focus-return';
import { IconMore } from '@/components/ui/icons';
import { useI18n } from '@/i18n';
import { menuPhotoImport } from '@/lib/flags';
import { menuActions } from '../../domain/menu-actions';
import styles from './menu.module.css';

/**
 * The menu screen's actions: the price edit stands alone as the one primary,
 * and the two imports sit behind a menu, because a vendor edits prices mid
 * shift and imports a spreadsheet once.
 */
export function MenuActionsBar() {
  const { t } = useI18n();
  const actions = menuActions({ photoImport: menuPhotoImport });
  const [open, setOpen] = useState(false);
  const root = useRef<HTMLDivElement>(null);
  // Escape closes the menu, so focus goes back to the trigger that opened it
  // instead of falling to the body when the menu's own item unmounts.
  useFocusReturn(open);

  useEffect(() => {
    if (!open) return undefined;
    const onPointer = (event: PointerEvent) => {
      if (!root.current?.contains(event.target as Node)) setOpen(false);
    };
    const onKey = (event: KeyboardEvent) => {
      if (event.key === 'Escape') setOpen(false);
    };
    document.addEventListener('pointerdown', onPointer);
    document.addEventListener('keydown', onKey);
    return () => {
      document.removeEventListener('pointerdown', onPointer);
      document.removeEventListener('keydown', onKey);
    };
  }, [open]);

  return (
    <div className={styles.actions}>
      <LinkButton variant="primary" href={actions.primary.href}>
        {t(actions.primary.key)}
      </LinkButton>
      <div className={styles.actionMenuRoot} ref={root}>
        <Button
          variant="secondary"
          className={styles.actionMenuTrigger}
          aria-haspopup="menu"
          aria-expanded={open}
          onClick={() => setOpen((value) => !value)}
        >
          <span>{t('menu.importMenu')}</span>
          <IconMore size="sm" />
        </Button>
        {open ? (
          // pointer-only scrim: Escape and the trigger are the keyboard route
          // unslop-anything-ignore clickable-div
          <div className={styles.actionScrim} aria-hidden="true" onClick={() => setOpen(false)} />
        ) : null}
        {open ? (
          <ul className={styles.actionMenu} role="menu">
            {actions.imports.map((action) => (
              <li key={action.href} role="none">
                <Link
                  role="menuitem"
                  href={action.href}
                  className={styles.actionMenuItem}
                  onClick={() => setOpen(false)}
                >
                  {t(action.key)}
                </Link>
              </li>
            ))}
          </ul>
        ) : null}
      </div>
    </div>
  );
}
