// Adding a weighed item from the dashboard's grid.
//
// The add-item form asks for a name and a price. A supermarket needs a third
// shape: a kilo price and the amounts it sells in (125 g, 500 g, 1 kg). What the
// form checks here is what 0373 refuses at approval, so a vendor is told in the
// form rather than after an admin sees a proposal that cannot go live.
import assert from 'node:assert/strict'
import { test } from 'node:test'

import { checkNewItem, emptyNewItem } from '../src/features/menu-board/domain/newItem.ts'
import { parsePricePiasters } from '../src/features/menu-import/domain/importRows.ts'
import { buildProposal } from '../src/features/menu-import/domain/proposals.ts'

const parsePounds = (raw: string): number | null => {
  const value = Number(raw.replace(',', '.'))
  if (!Number.isFinite(value) || value <= 0) return null
  return Math.round(value * 100)
}

const weighedForm = {
  ...emptyNewItem,
  nameAr: 'رز',
  nameEn: 'Rice',
  soldByWeight: true,
  pricePerKilo: '45',
  amountsGrams: '250, 500, 1000',
}

test('the form starts as a plain item', () => {
  assert.equal(emptyNewItem.soldByWeight, false)
  assert.equal(emptyNewItem.pricePerKilo, '')
  assert.equal(emptyNewItem.amountsGrams, '')
})

test('a weighed item carries its kilo price and its amounts into the proposal', () => {
  const checked = checkNewItem(weighedForm, 'Grains', parsePounds)
  assert.equal(checked.ok, true)
  if (!checked.ok) return
  assert.equal(checked.product.soldByWeight, true)
  assert.equal(checked.product.pricePerKgPiasters, 4500)
  assert.deepEqual(checked.product.weightGrams, [250, 500, 1000])
  const proposal = buildProposal(checked.product)
  assert.equal(proposal.sold_by_weight, true)
  assert.equal(proposal.price_per_kg, 4500)
  assert.deepEqual(proposal.weight_options, [{ grams: 250 }, { grams: 500 }, { grams: 1000 }])
})

test('a weighed item with no kilo price is refused in the form', () => {
  const checked = checkNewItem({ ...weighedForm, pricePerKilo: '' }, 'Grains', parsePounds)
  assert.deepEqual(checked, { ok: false, problem: 'kiloPriceBad' })
})

test('a kilo price of zero is refused in the form, not at approval', () => {
  // the shopkeeper typing "0" must be told here: the server refuses it at
  // approval with words meant for a developer (QA fault 2)
  // the real parser, which the form actually uses: "0" is a price it reads
  const checked = checkNewItem({ ...weighedForm, pricePerKilo: '0' }, 'Grains', parsePricePiasters)
  assert.deepEqual(checked, { ok: false, problem: 'kiloPriceBad' })
})

test('a weighed item with no amounts is refused in the form', () => {
  const checked = checkNewItem({ ...weighedForm, amountsGrams: '  ' }, 'Grains', parsePounds)
  assert.deepEqual(checked, { ok: false, problem: 'amountsMissing' })
})

test('an amount that is not whole grams is refused', () => {
  const checked = checkNewItem({ ...weighedForm, amountsGrams: '250, half' }, 'Grains', parsePounds)
  assert.deepEqual(checked, { ok: false, problem: 'amountsBad' })
})

test('a plain item is unchanged', () => {
  const checked = checkNewItem({ ...emptyNewItem, nameEn: 'Tea', price: '100' }, 'Grains', parsePounds)
  assert.equal(checked.ok, true)
  if (!checked.ok) return
  assert.equal(checked.product.soldByWeight, undefined)
  const proposal = buildProposal(checked.product)
  assert.equal(proposal.sold_by_weight, undefined)
})
