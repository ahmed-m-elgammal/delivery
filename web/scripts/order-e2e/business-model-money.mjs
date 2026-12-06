// The money arithmetic of the business-model journey: what the ledger must
// write for one delivered platform part, and the reconciliation that splits one
// order's money into the three parties. Pure functions with no network and no
// database, so they can be tested on their own and shown to catch a leak.
//
// The rows and signs are 0028's: vendor_food_due = items - vendor_discount;
// cash_collected = items - both discounts + fee - delivery_discount;
// rider_earning = -(fee - commission); platform_fee = commission;
// promo_cost = -(promo discount + delivery discount) when the platform funds it.

// ---- the arithmetic, exported so a test can prove it bites ---------------

/**
 * The ledger rows 0028 writes for one delivered platform part: the same four
 * (plus the promo cost when the platform funds one) and the same signs.
 * vendor_food_due = items - vendor_discount; cash_collected = items - both
 * discounts + fee - delivery_discount; rider_earning = -(fee - commission);
 * platform_fee = commission; promo_cost = -(promo + delivery discount).
 */
export function expectedLedgerRows({
  items, vendorDiscount, promoDiscount, fee, deliveryDiscount, commissionPct,
}) {
  const commission = Math.round((fee * commissionPct) / 100);
  const rows = [
    { entry_type: 'vendor_food_due', account_type: 'vendor', amount: items - vendorDiscount },
    {
      entry_type: 'cash_collected',
      account_type: 'rider',
      amount: items - vendorDiscount - promoDiscount + fee - deliveryDiscount,
    },
    { entry_type: 'rider_earning', account_type: 'rider', amount: -(fee - commission) },
    { entry_type: 'platform_fee', account_type: 'platform', amount: commission },
  ];
  const promoCost = promoDiscount + deliveryDiscount;
  if (promoCost > 0) {
    rows.push({ entry_type: 'promo_cost', account_type: 'platform', amount: -promoCost });
  }
  return rows;
}

/**
 * The deliverable: the customer's money split into the three parties and the
 * promo the platform funded, and the cash the rider holds split into what he
 * keeps and what he hands in. Every residual must be 0 piasters.
 *
 *   charged = vendor + rider earning + platform cut + promo cost (negative)
 *   cash the rider collected = his earning + what he handed in
 *   cash the rider collected = what the customer was charged (cash on delivery)
 */
export function reconcile({
  charged, cashCollected, vendorFoodDue, riderEarning, platformFee, promoCost, handIn,
}) {
  const residual = charged - (vendorFoodDue + riderEarning + platformFee + promoCost);
  const cashResidual = cashCollected - (riderEarning + handIn);
  const chargeVsCash = charged - cashCollected;
  return {
    residual,
    cashResidual,
    chargeVsCash,
    ok: residual === 0 && cashResidual === 0 && chargeVsCash === 0,
  };
}

// what money a screen shows, and separately whether it shows an earning
export const MONEY_KEYS = /piasters|amount|fee|earning|commission|payout|discount|due/i;
export const EARNING_KEYS = /earning|commission/i;

export function keysMentioning(json, pattern) {
  const found = [];
  const walk = (v, path) => {
    if (Array.isArray(v)) v.forEach((x, i) => walk(x, `${path}[${i}]`));
    else if (v && typeof v === 'object') {
      for (const [k, x] of Object.entries(v)) {
        if (pattern.test(k)) found.push(path ? `${path}.${k}` : k);
        walk(x, path ? `${path}.${k}` : k);
      }
    }
  };
  walk(json, '');
  return found;
}

