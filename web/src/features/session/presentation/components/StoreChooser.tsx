'use client';

import { Button } from '@/components/ui/Button';
import { EmptyState } from '@/components/ui/EmptyState';
import { useI18n } from '@/i18n';
import { useVendorIdentity } from '../VendorSessionProvider';
import gate from './vendor-gate.module.css';

/**
 * The question a login that covers more than one store is asked, once, instead
 * of the dashboard quietly acting for whichever membership is oldest.
 *
 * It is the means to act, not just a message: the store picked here is what the
 * screens show and what every store-scoped call carries to the server, and it is
 * remembered for the next visit.
 */
export function StoreChooser() {
  const { t, locale } = useI18n();
  const { stores, chooseStore } = useVendorIdentity();

  return (
    <div className={gate.page}>
      <div className={gate.card}>
        <EmptyState title={t('session.chooseStore.title')} hint={t('session.chooseStore.hint')} />
        <ul className={gate.stores}>
          {stores.map((store) => {
            const name = (locale === 'ar' ? store.nameAr : store.nameEn) || store.nameEn || store.nameAr;
            return (
              <li key={store.id}>
                <Button variant="secondary" onClick={() => chooseStore(store.id)}>
                  {name}
                </Button>
              </li>
            );
          })}
        </ul>
      </div>
    </div>
  );
}
