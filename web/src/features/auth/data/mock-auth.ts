import type { AuthRepository } from '../domain/auth';

// Demo seam used when no Supabase URL and key are configured at build time.
const MOCK_LATENCY_MS = 650;

export const mockAuthRepository: AuthRepository = {
  async signIn() {
    await new Promise((resolve) => window.setTimeout(resolve, MOCK_LATENCY_MS));
  },
  async signOut() {},
  async hasSession() {
    return false;
  },
  async requestPasswordReset() {},
  async setNewPassword() {},
  async isAdmin() {
    return false;
  },
};
