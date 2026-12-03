'use client';

import { useCallback, useState } from 'react';
import { authRepository } from '../data/mock-auth';

const MIN_PASSWORD_LENGTH = 6;

export interface LoginState {
  identifier: string;
  password: string;
  showPassword: boolean;
  submitting: boolean;
  errorKey: string | null;
  identifierErrorKey: string | null;
  passwordErrorKey: string | null;
  setIdentifier: (value: string) => void;
  setPassword: (value: string) => void;
  toggleShowPassword: () => void;
  submit: () => Promise<void>;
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
      window.location.assign('/');
    } catch {
      setErrorKey('login.errorInvalid');
      setSubmitting(false);
    }
  }, [identifier, password]);

  return {
    identifier,
    password,
    showPassword,
    submitting,
    errorKey,
    identifierErrorKey,
    passwordErrorKey,
    setIdentifier,
    setPassword,
    toggleShowPassword: () => setShowPassword((value) => !value),
    submit,
  };
}
