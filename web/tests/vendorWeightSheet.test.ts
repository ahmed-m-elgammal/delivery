// Editing a live item's weight from the sheet (0376, 0377).
//
// A supermarket's rice is already on its menu. The sheet has to open it showing
// what is set today - the kilo price and the amounts - because a form that opens
// blank would wipe them on the next save. And what it sends is only what moved,
// because the server applies every key it is handed.
import assert from 'node:assert/strict'
import { test } from 'node:test'

import { draftFor, sheetEdit } from '../src/features/menu-board/domain/itemSheet.ts'
import { itemEditProposal, type MenuItem } from '../src/features/menu/domain/menu.ts'

const parsePrice = (raw: string): number | null => {
  const value = Number(raw.replace(',', '.'))
  if (!Number.isFinite(value) || value <= 0) return null
  return Math.round(value * 100)
}

const rice: MenuItem = {
  id: 'rice',
  categoryId: 'grains',
  nameAr: 'رز',
  nameEn: 'Rice',
  available: true,
  needsPreparation: true,
  pendingEdit: false,
  imageKey: '',
  pendingPhotoKey: '',
  pendingPhotoRemoved: false,
  sortOrder: 1,
  variants: [{ id: 'rice-v', labelAr: '', labelEn: '', pricePiasters: 0 }],
  soldByWeight: true,
  pricePerKgPiasters: 4500,
  weightGrams: [250, 500, 1000],
}

const bag: MenuItem = {
  ...rice,
  id: 'bag',
  nameAr: 'شاي',
  nameEn: 'Tea',
  variants: [{ id: 'bag-v', labelAr: '', labelEn: '', pricePiasters: 10000 }],
  soldByWeight: false,
  pricePerKgPiasters: null,
  weightGrams: [],
}

test('a weighed item opens showing its own kilo price and amounts', () => {
  const draft = draftFor(rice)
  assert.equal(draft.soldByWeight, true)
  assert.equal(draft.pricePerKilo, '45')
  assert.equal(draft.amountsGrams, '250, 500, 1000')
})

test('a plain item opens as a plain one', () => {
  const draft = draftFor(bag)
  assert.equal(draft.soldByWeight, false)
  assert.equal(draft.pricePerKilo, '')
  assert.equal(draft.amountsGrams, '')
})

test('saving a weighed item untouched sends nothing', () => {
  const result = sheetEdit(rice, draftFor(rice), parsePrice)
  assert.equal(result.edit, null)
  assert.equal(result.problem, 'noChange')
})

test('a plain item becomes weighed, and the proposal carries all three keys', () => {
  const draft = { ...draftFor(bag), soldByWeight: true, pricePerKilo: '45', amountsGrams: '250, 500' }
  const result = sheetEdit(bag, draft, parsePrice)
  assert.equal(result.problem, null)
  const proposal = itemEditProposal(result.edit!)
  assert.equal(proposal.sold_by_weight, true)
  assert.equal(proposal.price_per_kg, 4500)
  assert.deepEqual(proposal.weight_options, [{ grams: 250 }, { grams: 500 }])
})

test('a weighed item can be switched back to a plain one', () => {
  // switching back means naming the price of a bag again: a plain item priced
  // zero cannot be sold, and the sheet says so rather than sending it
  const blank = { ...draftFor(rice), soldByWeight: false }
  assert.deepEqual(sheetEdit(rice, blank, parsePrice), { edit: null, problem: 'badPrice' })
  const draft = { ...blank, prices: { 'rice-v': '50' } }
  const result = sheetEdit(rice, draft, parsePrice)
  const proposal = itemEditProposal(result.edit!)
  assert.equal(proposal.sold_by_weight, false)
  assert.equal('price_per_kg' in proposal, false)
  assert.deepEqual(proposal.variants, [{ id: 'rice-v', price: 5000 }])
})

test('a weighed item with no kilo price is refused in the sheet', () => {
  const draft = { ...draftFor(bag), soldByWeight: true, pricePerKilo: '', amountsGrams: '500' }
  assert.deepEqual(sheetEdit(bag, draft, parsePrice), { edit: null, problem: 'kiloPriceBad' })
})

test('a weighed item with no amounts is refused in the sheet', () => {
  const draft = { ...draftFor(bag), soldByWeight: true, pricePerKilo: '45', amountsGrams: ' ' }
  assert.deepEqual(sheetEdit(bag, draft, parsePrice), { edit: null, problem: 'amountsMissing' })
})

test('an amount that is not whole grams is refused in the sheet', () => {
  const draft = { ...draftFor(bag), soldByWeight: true, pricePerKilo: '45', amountsGrams: '250, x' }
  assert.deepEqual(sheetEdit(bag, draft, parsePrice), { edit: null, problem: 'amountsBad' })
})
