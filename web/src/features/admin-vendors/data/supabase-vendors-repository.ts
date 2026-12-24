import type { SupabaseClient } from '@supabase/supabase-js';
import type { AdminVendorsRepository } from '../domain/vendors-repository.ts';
import {
  BranchLocationError,
  branchLocationFailureFor,
  parseBranchRow,
  type BranchRow,
} from '../domain/branch-location.ts';
import {
  parseVendorLogin,
  VendorLoginError,
  vendorLoginFailureFrom,
  type VendorLogin,
} from '../domain/vendor-login.ts';
import {
  parseVendorReset,
  VendorResetError,
  vendorResetFailureFrom,
  type VendorReset,
} from '../domain/vendor-reset.ts';
import {
  VendorsError,
  vendorFailureFor,
  type AdminVendor,
  type VendorDeliveryMode,
  type VendorEdit,
  type VendorPhone,
  type VendorStatus,
  type VendorTypeOption,
} from '../domain/vendors.ts';

interface VendorRow {
  id: string;
  slug: string;
  type_code: AdminVendor['typeCode'];
  name: { ar?: string; en?: string };
  status: VendorStatus;
  delivery_mode: VendorDeliveryMode;
  is_busy: boolean;
  /** 0316: absent on an older payload, so it is read as off. */
  auto_confirm?: boolean;
  branch_count: number;
  staff_count: number;
  orders_today: number;
  /** 0151: the cancelled ones, counted apart. Absent on an older payload. */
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
    // the numbers come from the branches, in their own read below
    phones: [],
    autoConfirm: row.auto_confirm === true,
    branchCount: Number(row.branch_count),
    staffCount: Number(row.staff_count),
    ordersToday: Number(row.orders_today),
    ordersTodayCancelled: Number(row.orders_today_cancelled ?? 0),
  };
}

/** One branch's numbers, as vendor_branches holds them. */
interface BranchPhoneRow {
  vendor_id: string;
  name: string | null;
  phones: string[] | null;
}

/**
 * Every shop's numbers in one read, keyed by vendor.
 *
 * The phone lives on the branch, not on the shop: vendor_branches.phones (0003)
 * is the list the shop keeps for itself from its own dashboard (0051), and
 * vendor_branches carries a read policy for everyone (0017), so the console
 * reads the real numbers instead of holding a copy that can go stale.
 *
 * Null when the read failed. A shop with no number answers an empty list, and
 * the two must not look alike on screen: "no phone on file" is a statement
 * about the shop, and a failed read is not.
 */
async function branchPhones(
  client: SupabaseClient,
  vendorIds: string[],
): Promise<Map<string, VendorPhone[]> | null> {
  if (vendorIds.length === 0) return new Map();
  const { data, error } = await client
    .from('vendor_branches')
    .select('vendor_id,name,phones,created_at')
    .in('vendor_id', vendorIds)
    .order('created_at');
  if (error) return null;
  const byVendor = new Map<string, VendorPhone[]>();
  for (const row of (data ?? []) as BranchPhoneRow[]) {
    const numbers = byVendor.get(row.vendor_id) ?? [];
    for (const raw of row.phones ?? []) {
      const number = raw.trim();
      // the same number on two branches is one number to call
      if (number !== '' && !numbers.some((known) => known.number === number)) {
        numbers.push({ branch: (row.name ?? '').trim(), number });
      }
    }
    byVendor.set(row.vendor_id, numbers);
  }
  return byVendor;
}

interface LoginWire {
  error?: unknown;
  email?: unknown;
}

/**
 * The answer when supabase-js reports the call as an error: the Response is on
 * `context`. A request that never reached the function has none, and that is a
 * plain failure - except a 404, which is the gateway saying the function is not
 * deployed on this project.
 */
async function loginErrorAnswer(
  error: unknown,
): Promise<{ status: number; body: LoginWire }> {
  const response = (error as { context?: Response } | null)?.context;
  if (!response) return { status: 0, body: {} };
  const body = (await response.json().catch(() => ({}))) as LoginWire;
  return { status: response.status, body };
}

/** Runs on the signed-in admin's session; a non-admin gets 42501 back. */
export function createSupabaseVendorsRepository(client: SupabaseClient): AdminVendorsRepository {
  const fail = (error: { code?: string; message?: string }): never => {
    throw new VendorsError(vendorFailureFor(error));
  };
  // The branch point answers with its own codes, so the screen can word a
  // refused point apart from a refused vendor write.
  const failLocation = (error: { code?: string; message?: string }): never => {
    throw new BranchLocationError(branchLocationFailureFor(error));
  };
  return {
    async list() {
      const { data, error } = await client.rpc('admin_vendors_list');
      if (error) fail(error);
      const vendors = ((data ?? []) as VendorRow[]).map(parseVendorRow);
      const phones = await branchPhones(
        client,
        vendors.map((vendor) => vendor.id),
      );
      return vendors.map((vendor) => ({
        ...vendor,
        phones: phones === null ? null : (phones.get(vendor.id) ?? []),
      }));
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
    async edit(vendorId, edit: VendorEdit) {
      const { error } = await client.rpc('admin_edit_vendor', {
        p_vendor_id: vendorId,
        p_name: { ar: edit.nameAr.trim(), en: edit.nameEn.trim() },
        p_type_code: edit.typeCode,
        p_delivery_mode: edit.deliveryMode,
        p_auto_confirm: edit.autoConfirm,
      });
      if (error) fail(error);
    },
    async types(): Promise<VendorTypeOption[]> {
      // the table the database validates against, so the picker and the function
      // agree by construction: a type added to vendor_types is offered here with
      // no code change, and one retired there stops being offered
      const { data, error } = await client
        .from('vendor_types')
        .select('code,name,sort_order')
        .eq('is_active', true)
        .order('sort_order');
      if (error) fail(error);
      return ((data ?? []) as { code: string; name?: { ar?: string; en?: string } }[]).map(
        (row) => ({
          code: row.code,
          nameAr: row.name?.ar ?? row.code,
          nameEn: row.name?.en ?? row.code,
        }),
      );
    },
    async assignOwner(vendorId, email) {
      const { error } = await client.rpc('admin_assign_vendor_staff_by_email', {
        p_vendor_id: vendorId,
        p_email: email.trim(),
        p_staff_role: 'owner',
      });
      if (error) fail(error);
    },
    async createOwnerLogin(vendorId, login): Promise<VendorLogin> {
      // One of the two, never both: a named address is linked as it is, and a
      // new login is made with the password the admin is looking at.
      const body: Record<string, string> = { vendor_id: vendorId };
      const existing = (login.existingEmail ?? '').trim();
      if (existing !== '') body.existing_email = existing;
      else body.password = login.password;
      const { data, error } = await client.functions.invoke('create-vendor-login', { body });
      if (error) {
        const answer = await loginErrorAnswer(error);
        const code = vendorLoginFailureFrom(answer.status, String(answer.body.error ?? ''));
        const email = typeof answer.body.email === 'string' ? answer.body.email : null;
        throw new VendorLoginError(code, email);
      }
      return parseVendorLogin(data, existing);
    },
    async resetOwnerPassword(vendorId, password): Promise<VendorReset> {
      // The password only: the function reads the shop's owner itself, so a
      // screen cannot point it at another shop or another login.
      const { data, error } = await client.functions.invoke('reset-vendor-password', {
        body: { vendor_id: vendorId, password },
      });
      if (error) {
        const answer = await loginErrorAnswer(error);
        throw new VendorResetError(
          vendorResetFailureFrom(answer.status, String(answer.body.error ?? '')),
        );
      }
      const parsed = parseVendorReset(data);
      // The password is only called set when the function says it was set. An
      // empty or unexpected answer must never read back as a successful reset.
      if (parsed.status !== 'reset') throw new VendorResetError('failed');
      return parsed;
    },
    async ownerLogin(vendorId): Promise<VendorReset> {
      // The same function, asked without a password: it answers the owner's
      // address and writes nothing.
      const { data, error } = await client.functions.invoke('reset-vendor-password', {
        body: { vendor_id: vendorId },
      });
      if (error) {
        const answer = await loginErrorAnswer(error);
        throw new VendorResetError(
          vendorResetFailureFrom(answer.status, String(answer.body.error ?? '')),
        );
      }
      const answer = parseVendorReset(data);
      // A read is only a read: an answer that is not the owner read is not
      // taken for one.
      if (answer.status !== 'owner') throw new VendorResetError('failed');
      return answer;
    },
    async branches(vendorId) {
      const { data, error } = await client.rpc('admin_vendor_branches', { p_vendor_id: vendorId });
      if (error) failLocation(error);
      return ((data ?? []) as BranchRow[]).map(parseBranchRow);
    },
    async setBranchLocation(branchId, point) {
      const { error } = await client.rpc('admin_set_branch_location', {
        p_branch_id: branchId,
        p_lat: point === null ? null : point.lat,
        p_lon: point === null ? null : point.lon,
      });
      if (error) failLocation(error);
    },
  };
}
