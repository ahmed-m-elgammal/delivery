'use client';

import { useEffect, useRef, useState, type FormEvent } from 'react';
import { Button } from '@/components/ui/Button';
import { Callout } from '@/components/ui/Callout';
import { TextField } from '@/components/ui/TextField';
import { useI18n } from '@/i18n';
import { generatePassword, loginAddress, type VendorLogin } from '../../domain/vendor-login';
import {
  VENDOR_TYPES,
  missingVendorFields,
  typeLabel,
  type NewVendor,
  type VendorField,
  type VendorType,
  type VendorTypeOption,
} from '../../domain/vendors';
import { loginForRetry, previewShop, type CreateOutcome } from '../create-flow';
import type { AdminVendorsState } from '../useAdminVendors';
import { CopyValue } from './CopyValue';
import { VendorLoginReady } from './VendorLoginReady';
import styles from './vendor-form.module.css';

const EMPTY: NewVendor = { typeCode: 'restaurant', slug: '', nameAr: '', nameEn: '', deliveryMode: 'platform_riders' };

/**
 * Adds a vendor and makes its login in one action, so the shop is ready to sign
 * in the moment it exists. Sits in a sheet behind the "add a vendor" button.
 *
 * The address and the password are on screen before the admin confirms: he
 * reads them out or hands them over, and no mail is sent to anybody. When the
 * sheet stays open after the action it is showing the pair the server made,
 * which is the one that works.
 */
export function VendorCreateForm({
  state,
  onClose,
  focusFirst = false,
}: {
  state: AdminVendorsState;
  onClose?: () => void;
  /** The admin just opened it; a sheet that opens by itself on an empty list leaves focus alone. */
  focusFirst?: boolean;
}) {
  const { t, locale } = useI18n();
  // The picker is the database's list, the same one the edit sheet offers, so a
  // type added to vendor_types can be chosen when a shop is created too. The
  // constant is only the fallback for a demo build or a type read that failed.
  const typeOptions: VendorTypeOption[] =
    state.types.length > 0
      ? state.types
      : VENDOR_TYPES.map((code) => ({ code, nameAr: code, nameEn: code }));
  const [draft, setDraft] = useState<NewVendor>(EMPTY);
  // Which fields the last submit found missing, so each one carries its own
  // message instead of the screen saying "check the fields" at nobody.
  const [missing, setMissing] = useState<VendorField[]>([]);
  const [password, setPassword] = useState(() => generatePassword());
  const [existingEmail, setExistingEmail] = useState('');
  const [outcome, setOutcome] = useState<CreateOutcome | null>(null);
  // The name the shop was made with. Once the shop exists the fields can still
  // be typed in, and the preview must not follow them: the address on screen has
  // to be the one the retry will use.
  const [submitted, setSubmitted] = useState<{ nameEn: string; slug: string } | null>(null);
  const form = useRef<HTMLFormElement>(null);

  const edit = (field: VendorField, value: string) => {
    setDraft((current) => ({ ...current, [field]: value }));
    setMissing((current) => current.filter((name) => name !== field));
  };

  const errorFor = (field: VendorField) => {
    if (!missing.includes(field)) return null;
    return field === 'slug' ? t('admin.vendors.fieldSlug') : t('admin.vendors.fieldRequired');
  };

  // The sheet opens right under the button, so for a keyboard user it may as
  // well not exist until the cursor moves into it. VendorsView hands focus back
  // to the button when the sheet closes.
  useEffect(() => {
    if (!focusFirst) return;
    form.current?.querySelector<HTMLElement>('input, select, textarea')?.focus({ preventScroll: true });
  }, [focusFirst]);

  const login = () => ({ password, existingEmail: existingEmail.trim() });

  const submit = async (event: FormEvent) => {
    event.preventDefault();
    const absent = missingVendorFields(draft);
    setMissing(absent);
    if (absent.length > 0) {
      form.current?.querySelector<HTMLElement>(`[name="${absent[0]}"]`)?.focus();
      return;
    }
    setSubmitted({ nameEn: draft.nameEn, slug: draft.slug });
    setOutcome(await state.create(draft, login()));
  };

  const retry = async () => {
    if (outcome?.stage !== 'login') return;
    setOutcome(await state.createLogin(outcome.vendorId, loginForRetry(outcome, login())));
  };

  if (outcome?.stage === 'done') {
    const made: VendorLogin = outcome.login;
    return (
      <VendorLoginReady
        login={made}
        password={made.created ? password : ''}
        onClose={onClose ?? (() => setOutcome(null))}
      />
    );
  }

  const named = existingEmail.trim() !== '';
  const shopFailure = outcome?.stage === 'vendor' ? outcome.failure : null;
  const loginFailure = outcome?.stage === 'login' ? outcome.failure : null;
  // Once the shop exists the preview is the shop's own name, never the field.
  const preview = previewShop(draft, submitted, outcome?.stage === 'login');
  const previewAddress = loginAddress(preview.nameEn, preview.slug);
  const keptEmail = outcome?.stage === 'login' ? outcome.keptEmail : null;

  return (
    <form
      ref={form}
      id="vendor-create-panel"
      className={styles.form}
      onSubmit={submit}
      aria-label={t('admin.vendors.add')}
    >
      <div className={styles.grid}>
        <TextField label={t('admin.vendors.nameAr')} name="nameAr" value={draft.nameAr}
          error={errorFor('nameAr')}
          onChange={(e) => edit('nameAr', e.target.value)} />
        <TextField label={t('admin.vendors.nameEn')} name="nameEn" value={draft.nameEn}
          error={errorFor('nameEn')}
          onChange={(e) => edit('nameEn', e.target.value)} />
        <TextField label={t('admin.vendors.slug')} name="slug" value={draft.slug} dir="ltr"
          error={errorFor('slug')}
          onChange={(e) => edit('slug', e.target.value.toLowerCase())} />
        <label className={styles.select}>
          <span>{t('admin.vendors.typeLabel')}</span>
          <select value={draft.typeCode} onChange={(e) => setDraft({ ...draft, typeCode: e.target.value as VendorType })}>
            {typeOptions.map((type) => (
              <option key={type.code} value={type.code}>
                {state.types.length > 0
                  ? typeLabel(state.types, type.code, locale)
                  : t(`admin.vendors.type.${type.code}`)}
              </option>
            ))}
          </select>
        </label>
        <label className={styles.select}>
          <span>{t('admin.vendors.modeLabel')}</span>
          <select value={draft.deliveryMode}
            onChange={(e) => setDraft({ ...draft, deliveryMode: e.target.value as NewVendor['deliveryMode'] })}>
            <option value="platform_riders">{t('admin.vendors.mode.platform_riders')}</option>
            <option value="own_riders">{t('admin.vendors.mode.own_riders')}</option>
          </select>
        </label>
        <TextField label={t('admin.vendors.login.existingLabel')} name="existingEmail" value={existingEmail}
          dir="ltr" inputMode="email" autoComplete="off"
          placeholder={t('admin.vendors.login.existingHint')}
          onChange={(e) => setExistingEmail(e.target.value)} />
      </div>

      <p className={styles.loginHint}>{t('admin.vendors.login.hint')}</p>

      {named ? (
        <p className={styles.loginNote}>{t('admin.vendors.login.existingNote')}</p>
      ) : (
        <div className={styles.loginPreview}>
          <div className={styles.loginRow}>
            <span className={styles.loginLabel}>{t('admin.vendors.login.addressLabel')}</span>
            <bdi dir="ltr" className={styles.loginValue}>
              {previewAddress}
            </bdi>
            <CopyValue value={previewAddress} />
          </div>
          <div className={styles.loginRow}>
            <span className={styles.loginLabel}>{t('admin.vendors.login.passwordLabel')}</span>
            <bdi dir="ltr" className={styles.loginValue}>
              {password}
            </bdi>
            <CopyValue value={password} />
            <Button type="button" variant="quiet" onClick={() => setPassword(generatePassword())}>
              {t('admin.vendors.login.newPassword')}
            </Button>
          </div>
          <p className={styles.loginNote}>{t('admin.vendors.login.takenNote')}</p>
        </div>
      )}

      {shopFailure ? (
        <Callout tone="danger">{t(`admin.vendors.failure.${shopFailure}`)}</Callout>
      ) : null}

      {loginFailure ? (
        <Callout tone="warning" title={t('admin.vendors.login.shopAddedTitle')}>
          {t('admin.vendors.login.shopAddedBody')}{' '}
          {t(`admin.vendors.login.failure.${loginFailure}`, { email: keptEmail ?? previewAddress })}
        </Callout>
      ) : null}

      <div className={styles.actions}>
        {loginFailure ? (
          <Button type="button" variant="tonal" disabled={state.working} onClick={retry}>
            {t('admin.vendors.login.retry')}
          </Button>
        ) : (
          <Button type="submit" disabled={state.working}>
            {t('admin.vendors.addAction')}
          </Button>
        )}
        {onClose ? (
          <Button type="button" variant="secondary" onClick={onClose}>{t('admin.vendors.cancel')}</Button>
        ) : null}
      </div>
    </form>
  );
}
