import type { SupabaseClient } from '@supabase/supabase-js';
import type { AdminVendorsRepository } from '../domain/vendors-repository.ts';
import {
  VendorsError,
  vendorFailureFor,
  type AdminVendor,
  type VendorDeliveryMode,
  type VendorStatus,
} from '../domain/vendors.ts';

interface VendorRow {
  id: string;
  slug: string;
  type_code: AdminVendor['typeCode'];
  name: { ar?: string; en?: string };
  status: VendorStatus;
  delivery_mode: VendorDeliveryMode;
  is_busy: boolean;
  branch_count: number;
  staff_count: number;
  orders_today: number;
  /** 0148: the cancelled ones, counted apart. Absent on an older payload. */
  orders_today_cancelled?: number;
}

export function parseVendorRow(row: VendorRow): AdminVendor {
  return {
    id: row.id,
    slug: row.slug,
    nameAr: row.name.ar ?? row.name.en ?? row.slug,
    nameEn: row.name.en ?? row.name.ar ?? row.slug,
    typeCode: row.type_code,
    status: row.status,
    deliveryMode: row.delivery_mode,
    isBusy: row.is_busy,
    branchCount: Number(row.branch_count),
    staffCount: Number(row.staff_count),
    ordersToday: Number(row.orders_today),
    ordersTodayCancelled: Number(row.orders_today_cancelled ?? 0),
  };
}

/** Runs on the signed-in admin's session; a non-admin gets 42501 back. */
export function createSupabaseVendorsRepository(client: SupabaseClient): AdminVendorsRepository {
  const fail = (error: { code?: string; message?: string }): never => {
    throw new VendorsError(vendorFailureFor(error));
  };
  return {
    async list() {
      const { data, error } = await client.rpc('admin_vendors_list');
      if (error) fail(error);
      return ((data ?? []) as VendorRow[]).map(parseVendorRow);
    },
    async create(vendor) {
      const { data, error } = await client.rpc('admin_create_vendor', {
        p_type_code: vendor.typeCode,
        p_slug: vendor.slug,
        p_name: { ar: vendor.nameAr.trim(), en: vendor.nameEn.trim() },
        p_delivery_mode: vendor.deliveryMode,
      });
      if (error) fail(error);
      return data as string;
    },
    async setStatus(vendorId, status) {
      const { error } = await client.rpc('admin_set_vendor_status', { p_vendor_id: vendorId, p_status: status });
      if (error) fail(error);
    },
    async assignOwner(vendorId, email) {
      const { error } = await client.rpc('admin_assign_vendor_staff_by_email', {
        p_vendor_id: vendorId,
        p_email: email.trim(),
        p_staff_role: 'owner',
      });
      if (error) fail(error);
    },
  };
}
