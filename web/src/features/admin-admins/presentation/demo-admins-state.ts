// The state the Admins screen renders when there is no live list to read: the
// demo rows, ready, with the writes doing nothing. The view is the same one the
// live screen uses, so the demo shows the real layout and the real counts.
import type { AdminRow } from '../domain/admins';
import { DEMO_ADMINS } from '../data/demo-admins.ts';
import type { AdminAdminsState } from './useAdminAdmins';

const refusedWrite = async () => false;

export function demoAdminsState(rows: ReadonlyArray<AdminRow> = DEMO_ADMINS): AdminAdminsState {
  return {
    status: 'ready',
    stale: false,
    refused: false,
    admins: [...rows],
    reload: () => {},
    failure: null,
    working: false,
    invited: null,
    confirm: null,
    invite: refusedWrite,
    confirmInvite: refusedWrite,
    cancelConfirm: () => {},
  };
}
