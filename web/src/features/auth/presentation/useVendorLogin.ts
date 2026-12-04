'use client';

import { useCallback, useState } from 'react';
import { authRepository, isDemoAuth } from '../data/auth-repository';
import { SignInError } from '../domain/auth';

const MIN_PASSWORD_LENGTH = 6;

export interface LoginState {
  identifier: string;
  password: string;
  showPassword: boolean;
  submitting: boolean;
  /** Build has no Supabase config: sign-in is the demo seam. */
  demo: boolean;
  errorKey: string | null;
  identifierErrorKey: string | null;
  passwordErrorKey: string | null;
  setIdentifier: (value: string) => void;
  setPassword: (value: string) => void;
  toggleShowPassword: () => void;
  submit: () => Promise<void>;
  /** The forgot-password form is open in place of the sign-in form. */
  forgotOpen: boolean;
  resetSent: boolean;
  openForgot: () => void;
  closeForgot: () => void;
  sendReset: () => Promise<void>;
}

const ERROR_KEYS = {
  invalid: 'login.errorInvalid',
  unconfirmed: 'login.errorUnconfirmed',
  rateLimited: 'login.errorRateLimited',
  unavailable: 'login.errorUnavailable',
  weakPassword: 'login.errorWeak',
} as const;

function errorKeyFor(error: unknown): string {
  return ERROR_KEYS[error instanceof SignInError ? error.reason : 'unavailable'];
}

/** All login-screen logic; the form component only renders and forwards. */
export function useVendorLogin(): LoginState {
  const [identifier, setIdentifier] = useState('');
  const [password, setPassword] = useState('');
  const [showPassword, setShowPassword] = useState(false);
  const [submitting, setSubmitting] = useState(false);
  const [errorKey, setErrorKey] = useState<string | null>(null);
  const [identifierErrorKey, setIdentifierErrorKey] = useState<string | null>(null);
  const [passwordErrorKey, setPasswordErrorKey] = useState<string | null>(null);

  const [forgotOpen, setForgotOpen] = useState(false);
  const [resetSent, setResetSent] = useState(false);

  const sendReset = useCallback(async () => {
    if (identifier.trim().length === 0) {
      setIdentifierErrorKey('login.errorEmail');
      return;
    }
    setIdentifierErrorKey(null);
    setErrorKey(null);
    setSubmitting(true);
    try {
      await authRepository.requestPasswordReset(identifier.trim());
      setResetSent(true);
    } catch (error) {
      setErrorKey(errorKeyFor(error));
    }
    setSubmitting(false);
  }, [identifier]);

  const submit = useCallback(async () => {
    const identifierMissing = identifier.trim().length === 0;
    const passwordShort = password.length < MIN_PASSWORD_LENGTH;
    setIdentifierErrorKey(identifierMissing ? 'login.errorEmail' : null);
    setPasswordErrorKey(passwordShort ? 'login.errorPassword' : null);
    setErrorKey(null);
    if (identifierMissing || passwordShort) return;

    setSubmitting(true);
    try {
      await authRepository.signIn({ identifier: identifier.trim(), password });
      // an admin lands on the admin home, everyone else on the vendor board
      window.location.assign((await authRepository.isAdmin()) ? '/admin/' : '/');
    } catch (error) {
      setErrorKey(errorKeyFor(error));
      setSubmitting(false);
    }
  }, [identifier, password]);

  return {
    identifier,
    password,
    showPassword,
    submitting,
    demo: isDemoAuth,
    errorKey,
    identifierErrorKey,
    passwordErrorKey,
    setIdentifier,
    setPassword,
    toggleShowPassword: () => setShowPassword((value) => !value),
    submit,
    forgotOpen,
    resetSent,
    openForgot: () => {
      setErrorKey(null);
      setForgotOpen(true);
    },
    closeForgot: () => {
      setErrorKey(null);
      setResetSent(false);
      setForgotOpen(false);
    },
    sendReset,
  };
}
