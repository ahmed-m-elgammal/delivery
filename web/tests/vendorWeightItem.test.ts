// A weighed item a vendor makes in the dashboard (rules-v1 section 10).
//
// The vendor marks the item sold by the kilo, types the price per kilo and the
// amounts it sells in. The proposal that reaches the approval queue has to carry
// all three, because 0373 is what writes them onto the live item: a proposal
// that drops them is the defect this test exists for, and it is worse than no
// feature - the vendor believes it worked and the customer sees a plain item.
import assert from 'node:assert/strict'
import { test } from 'node:test'

import { buildProposal } from '../src/features/menu-import/domain/proposals.ts'
import type { ImportProduct } from '../src/features/menu-import/domain/importRows.ts'

const plain: ImportProduct = {
  nameAr: 'شاي',
  nameEn: 'Tea',
  category: 'حبوب',
  photoRef: null,
  variants: [{ line: 1, size: '', pricePiasters: 10000, available: true }],
}

const weighed: ImportProduct = {
  nameAr: 'رز',
  nameEn: 'Rice',
  category: 'حبوب',
  photoRef: null,
  variants: [{ line: 1, size: '', pricePiasters: 0, available: true }],
  soldByWeight: true,
  pricePerKgPiasters: 4500,
  weightGrams: [250, 500, 1000],
}

test('a weighed item carries its flag, its kilo price and its amounts', () => {
  const proposal = buildProposal(weighed)
  assert.equal(proposal.sold_by_weight, true)
  assert.equal(proposal.price_per_kg, 4500)
  assert.deepEqual(proposal.weight_options, [{ grams: 250 }, { grams: 500 }, { grams: 1000 }])
})

test('a plain item carries none of them, so approval behaves as it did', () => {
  const proposal = buildProposal(plain)
  assert.equal(proposal.sold_by_weight, undefined)
  assert.equal(proposal.price_per_kg, undefined)
  assert.equal(proposal.weight_options, undefined)
})

test('the variant row is still there, because a line points at it', () => {
  const proposal = buildProposal(weighed)
  assert.equal(proposal.variants.length, 1)
  assert.equal(proposal.variants[0].price, 0)
})
