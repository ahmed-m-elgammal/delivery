import type { Branch, BranchInput } from '../domain/branch';
import type { BranchRepository } from './branch-repository';

/**
 * The review build, with no backend: one branch held in memory. Saving moves
 * it, so the unsaved line clears; a refusal cannot be faked here.
 */
export function createFixtureBranchRepository(): BranchRepository {
  let branch: Branch = {
    id: 'branch-el-salam',
    nameAr: 'أبو طارق - السلام',
    nameEn: 'Abu Tarek - El Salam',
    addressAr: '٧ شارع التحرير، السلام، القاهرة',
    addressEn: '7 El Tahrir St, El Salam, Cairo',
    phones: ['+201000000000'],
    prepTimeMin: 25,
    isActive: true,
    closures: [
      {
        id: 'cl-1',
        startsAt: '2027-01-07',
        endsAt: '2027-01-07',
        reasonAr: 'عيد الميلاد المجيد',
        reasonEn: 'Coptic Christmas',
      },
    ],
  };

  return {
    async load() {
      return { ...branch, closures: branch.closures.map((closure) => ({ ...closure })) };
    },
    async save(_branchId, input: BranchInput) {
      branch = { ...branch, ...input };
      return { ...branch };
    },
  };
}
