-- 0382: pharmacies as a vendor kind, selling health products.
--
-- One row in vendor_types, and the notice a pharmacy's shop page carries. The
-- app already ships the badge (packages/shared_ui/assets/kinds/pharmacy.png),
-- both labels (kindPharmacy in catalog_en.arb and catalog_ar.arb) and a home
-- card that builds itself from this table in sort order
-- (packages/catalog/lib/src/data/catalog_mapper.dart:85-112), so the kind is
-- usable the moment the row exists.
--
-- The rule this kind carries, in AGENTS.md rule 6 and in docs/spec-v3.1.md: no
-- medicine. A pharmacy lists health products only. The definition of medicine,
-- and why the line is there rather than at "prescription", is section 3 of
-- docs/plan-pharmacy-vendor-kind-v1.md.
--
-- See docs/plan-pharmacy-load-v1.md for the load that uses this row.

insert into vendor_types (code, name, icon_key, sort_order, is_active) values
  ('pharmacy', '{"ar": "صيدلية", "en": "Pharmacy"}', 'pharmacy', 5, true)
on conflict (code) do update set
  name = excluded.name,
  icon_key = excluded.icon_key,
  sort_order = excluded.sort_order,
  is_active = true;

-- The one line a pharmacy's page carries saying what it does and does not sell
-- (plan-pharmacy-vendor-kind-v1, section 2.4). vendors.description exists and
-- nothing draws it; this is the column the shop page can read in both languages.
alter table vendors add column if not exists notice_i18n jsonb;

comment on column vendors.notice_i18n is
  'The line a shop page shows above the menu, both languages. Set by an admin. A pharmacy uses it to say what it does not sell.';
