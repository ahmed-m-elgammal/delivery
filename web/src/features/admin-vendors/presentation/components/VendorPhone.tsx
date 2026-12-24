'use client';

// A shop's phone, where an operator needs it: in the row, so a live order can be
// chased without opening anything, and on the Manage sheet, where every branch's
// number is listed. The numbers are the shop's own, kept on its branches (0003)
// and edited by the shop from its own dashboard (0051); the console only shows
// them, and never writes one.
import { useI18n } from '@/i18n';
import { firstPhone, telHref, type AdminVendor } from '../../domain/vendors';
import styles from './vendors.module.css';

/** The row's cell: one tap-to-call number, or the honest state of having none. */
export function VendorPhoneCell({ vendor }: { vendor: AdminVendor }) {
  const { t, locale } = useI18n();
  const name = locale === 'ar' ? vendor.nameAr : vendor.nameEn;
  if (vendor.phones === null) {
    return <span className={styles.phoneMissing}>{t('admin.vendors.phoneUnknown')}</span>;
  }
  const phone = firstPhone(vendor);
  if (!phone) {
    return <span className={styles.phoneMissing}>{t('admin.vendors.phoneNone')}</span>;
  }
  return (
    <a
      className={styles.phone}
      href={telHref(phone.number)}
      aria-label={t('admin.vendors.phoneCall', { name, number: phone.number })}
    >
      <bdi dir="ltr">{phone.number}</bdi>
    </a>
  );
}

/** The sheet's list: every number the shop answers on, with the branch it is. */
export function VendorPhoneList({ vendor }: { vendor: AdminVendor }) {
  const { t, locale } = useI18n();
  const name = locale === 'ar' ? vendor.nameAr : vendor.nameEn;
  const phones = vendor.phones;
  if (phones === null) {
    return <span className={styles.phoneMissing}>{t('admin.vendors.phoneUnknown')}</span>;
  }
  if (phones.length === 0) {
    return <span className={styles.phoneMissing}>{t('admin.vendors.phoneNone')}</span>;
  }
  const showBranch = phones.length > 1;
  return (
    <span className={styles.phoneList}>
      {phones.map((phone) => (
        <span key={`${phone.branch}-${phone.number}`} className={styles.phoneItem}>
          <a
            className={styles.phone}
            href={telHref(phone.number)}
            aria-label={t('admin.vendors.phoneCall', { name, number: phone.number })}
          >
            <bdi dir="ltr">{phone.number}</bdi>
          </a>
          {showBranch && phone.branch !== '' ? (
            <span className={styles.phoneBranch}>{phone.branch}</span>
          ) : null}
        </span>
      ))}
    </span>
  );
}
