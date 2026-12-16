'use client';

// Admin sign-in. Same form as the vendor login, addressed to admins: the vendor
// login keeps its own wording and an admin is never told "Vendor sign-in"
// (Ali, 15 Dec). SessionGate sends a signed-out visitor on an admin screen here.
import { BrandPanel } from '@/features/auth/presentation/components/BrandPanel';
import { LoginForm } from '@/features/auth/presentation/components/LoginForm';
import { useVendorLogin } from '@/features/auth/presentation/useVendorLogin';
import styles from '@/features/auth/presentation/components/login.module.css';

export default function AdminLoginPage() {
  const state = useVendorLogin();

  return (
    <main className={styles.page} data-brand="flat">
      <BrandPanel variant="admin" />
      <LoginForm state={state} variant="admin" />
    </main>
  );
}
