'use client';

// Vendor login (tasks.md 4.1). Fixture auth for now; see features/auth/data.
import { BrandPanel } from '@/features/auth/presentation/components/BrandPanel';
import { LoginForm } from '@/features/auth/presentation/components/LoginForm';
import { useVendorLogin } from '@/features/auth/presentation/useVendorLogin';
import styles from '@/features/auth/presentation/components/login.module.css';

export default function VendorLoginPage() {
  const state = useVendorLogin();

  return (
    <main className={styles.page}>
      <BrandPanel />
      <LoginForm state={state} />
    </main>
  );
}
