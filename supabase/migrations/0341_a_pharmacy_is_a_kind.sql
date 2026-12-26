-- 0341: a pharmacy is a vendor kind that sells health products.
--
-- Why this file is mostly inserts. The kind is data everywhere else already.
-- `vendor_types` (0003) is the table home builds its browse row from, and
-- `vendor_kind.dart` says in its own comment that a new kind needs its row and
-- its badge and nothing else. Both halves of the app side ship: the badge
-- `packages/shared_ui/assets/kinds/pharmacy.png`, the disc behind it
-- (`AppColors.kindDiscPharmacy`), the label in both languages (`kindPharmacy`
-- in catalog_en.arb and catalog_ar.arb), and the admin console's vendor-type
-- picker, which reads this table live (supabase-vendors-repository.ts), so a
-- pharmacy becomes creatable the day the row exists. Home drops a kind with no
-- open vendor (catalog_mapper.dart), so the card appears when the first
-- pharmacy opens and leaves when the last one closes.
--
-- What a pharmacy may sell is a product rule, not a schema rule: health
-- products only, never a medicine (`AGENTS.md` rule 6, `docs/spec-v3.1.md`).
-- It is enforced where a listing can be stopped - the approval queue every item
-- a vendor adds or edits passes through before a customer sees it - and not by
-- a check on the type, because the app cannot read an Arabic box and decide
-- whether what is in it is a medicine.
--
-- The order. 0003 seeds restaurant 1, market 2, supermarket 3, store 4. A
-- `home_kitchen` row was then put into the test project by hand at 5, and no
-- migration in the repo inserts that kind, so 5 was already taken when this
-- file was written. Two rows sharing a sort order is not a cosmetic problem:
-- Postgres may return them in either order, so home could draw Pharmacy and
-- Home Food Made in a different order between two reads with nobody deciding
-- it. So the row that was 3 and everything above it moves up one, and pharmacy
-- takes 3, which puts its card between restaurants and market.
--
-- That position is a builder reading, not Ali's decision: he asked for a
-- pharmacy kind, not for a place in this table, and he has not seen this
-- choice. It is flagged for him, and moving it later is one UPDATE.
--
-- The updates are keyed on `code` and do nothing on a project that never had
-- the row, and the insert keeps `on conflict do nothing` so a pharmacy type
-- created by hand keeps its own name and order.
--
-- Nothing else reads this order except the console's picker, which lists the
-- same rows, and supermarket and store are folded into the market card on home
-- (`catalog_mapper.dart`), so moving those two changes no screen.

insert into vendor_types (code, name, sort_order) values
  ('pharmacy', '{"ar": "صيدلية", "en": "Pharmacy"}', 3)
on conflict (code) do nothing;

update vendor_types set sort_order = 4 where code = 'supermarket';
update vendor_types set sort_order = 5 where code = 'store';
update vendor_types set sort_order = 6 where code = 'home_kitchen';
