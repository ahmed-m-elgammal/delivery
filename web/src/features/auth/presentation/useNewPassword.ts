'use client';

import { useCallback, useState } from 'react';
import { authRepository } from '../data/auth-repository';
import { newPasswordProblem, SignInError } from '../domain/auth';

export interface NewPasswordState {
  password: string;
  confirm: string;
  submitting: boolean;
  done: boolean;
  errorKey: string | null;
  setPassword: (value: string) => void;
  setConfirm: (value: string) => void;
  submit: () => Promise<void>;
}

/** The reset page: the link opened a session, this sets the new password on it. */
export function useNewPassword(): NewPasswordState {
  const [password, setPassword] = useState('');
  const [confirm, setConfirm] = useState('');
  const [submitting, setSubmitting] = useState(false);
  const [done, setDone] = useState(false);
  const [errorKey, setErrorKey] = useState<string | null>(null);

  const submit = useCallback(async () => {
    const problem = newPasswordProblem(password, confirm);
    setErrorKey(problem);
    if (problem) return;
    setSubmitting(true);
    try {
      await authRepository.setNewPassword(password);
      setDone(true);
    } catch (error) {
      const reason = error instanceof SignInError ? error.reason : 'unavailable';
      setErrorKey(reason === 'weakPassword' ? 'login.errorWeak' : reason === 'rateLimited' ? 'login.errorRateLimited' : 'login.errorUnavailable');
    }
    setSubmitting(false);
  }, [password, confirm]);

  return { password, confirm, submitting, done, errorKey, setPassword, setConfirm, submit };
}
