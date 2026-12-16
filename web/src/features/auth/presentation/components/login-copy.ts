/**
 * Which login wording a screen shows. The vendor login keeps the copy it always
 * had; the admin sign-in gets its own, because an admin must never be told
 * "Vendor sign-in" and a vendor should not read admin copy (Ali, 15 Dec).
 */
export type LoginVariant = 'vendor' | 'admin';

export interface LoginCopyKeys {
  title: string;
  subtitle: string;
  brandTitle: string;
  brandSubtitle: string;
  accountNote: string;
}

const VENDOR: LoginCopyKeys = {
  title: 'login.title',
  subtitle: 'login.subtitle',
  brandTitle: 'login.brandTitle',
  brandSubtitle: 'login.brandSubtitle',
  accountNote: 'login.accountNote',
};

const ADMIN: LoginCopyKeys = {
  title: 'admin.login.title',
  subtitle: 'admin.login.subtitle',
  brandTitle: 'admin.login.brandTitle',
  brandSubtitle: 'admin.login.brandSubtitle',
  accountNote: 'admin.login.accountNote',
};

export function loginCopy(variant: LoginVariant = 'vendor'): LoginCopyKeys {
  return variant === 'admin' ? ADMIN : VENDOR;
}
