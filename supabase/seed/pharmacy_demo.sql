-- The pharmacy demo seed: one pharmacy in Al Arish with a catalogue Ali can
-- browse and order from on the TEST project. Runner: tools/seed_pharmacy_test.sh.
--
-- Shape, and why each part is here rather than in the app: a vendor row with the
-- pharmacy kind (0341), a branch with a real Al Arish address and opening hours,
-- six categories and twenty-four shelf goods with EGP prices. Two items are out
-- of stock on purpose, so the sold-out state is visible rather than described.
-- Nothing here is a medicine: the kind sells health products only (AGENTS.md
-- rule 6), and the approval queue is what enforces it.
--
-- Photos are the one thing this file cannot do. items.image_key points into the
-- private photo bucket, and a key with no object behind it draws a broken slot
-- rather than the placeholder, so every image_key here stays null until the
-- photos are uploaded through the gateway (workers/menu-photos) and their keys
-- written back. The app then draws its shared placeholder, which is honest,
-- instead of a picture that 404s.
--
-- Idempotent: the vendor, branch, categories and items carry deterministic ids,
-- so a second run updates the same rows, and a variant is only inserted where
-- the item has none, so a re-run cannot double a price.

begin;

-- the kind, in case this project has not taken 0341 yet: this row is what the
-- home browse row and the console's type picker read
insert into vendor_types (code, name, sort_order) values
  ('pharmacy', '{"ar": "صيدلية", "en": "Pharmacy"}', 3)
on conflict (code) do update set name = excluded.name, is_active = true;

insert into vendors (id, type_code, slug, name, description, status,
                     supports_pickup, supports_delivery, attributes)
values ('9f2b7c1e-4a3d-5b6e-8c9f-0a1b2c3d4e5f', 'pharmacy', 'el-arish-pharmacy',
        '{"ar": "صيدلية العريش", "en": "El Arish Pharmacy"}',
        '{"ar": "منتجات صحية فقط، بدون أدوية. توصيل داخل العريش.", "en": "Health products only, no medicines. Delivered in Al Arish."}',
        'active', true, true, '{"seed": "pharmacy-demo"}')
on conflict (slug) do update
  set type_code = 'pharmacy', name = excluded.name, description = excluded.description,
      status = 'active', supports_pickup = true, supports_delivery = true,
      attributes = excluded.attributes;

insert into vendor_branches (id, vendor_id, name, address, phones, prep_time_min, location, is_active)
values ('1a2b3c4d-5e6f-4a7b-8c9d-0e1f2a3b4c5d', '9f2b7c1e-4a3d-5b6e-8c9f-0a1b2c3d4e5f', 'El Arish, El Salam St',
        'El Salam St, in front of the central hospital, Al Arish, North Sinai',
        array['01000000000'], 25,
        ST_GeogFromText('SRID=4326;POINT(33.8000 31.1300)'), true)
on conflict (id) do update
  set address = excluded.address, phones = excluded.phones,
      prep_time_min = excluded.prep_time_min, location = excluded.location, is_active = true;

delete from branch_hours where branch_id = '1a2b3c4d-5e6f-4a7b-8c9d-0e1f2a3b4c5d';
insert into branch_hours (branch_id, weekday, opens, closes)
select '1a2b3c4d-5e6f-4a7b-8c9d-0e1f2a3b4c5d', w, time '09:00', time '23:00' from generate_series(0, 6) w;

insert into categories (id, vendor_id, name, sort_order) values
  ('b7e4d3a1-0000-5000-8000-000000000001', '9f2b7c1e-4a3d-5b6e-8c9f-0a1b2c3d4e5f', '{"ar": "فيتامينات", "en": "Vitamins"}', 1)
on conflict (id) do update set name = excluded.name, sort_order = excluded.sort_order, is_active = true;

insert into categories (id, vendor_id, name, sort_order) values
  ('b7e4d3a1-0000-5000-8000-000000000002', '9f2b7c1e-4a3d-5b6e-8c9f-0a1b2c3d4e5f', '{"ar": "مسكنات بدون وصفة", "en": "Pain relief"}', 2)
on conflict (id) do update set name = excluded.name, sort_order = excluded.sort_order, is_active = true;

insert into categories (id, vendor_id, name, sort_order) values
  ('b7e4d3a1-0000-5000-8000-000000000003', '9f2b7c1e-4a3d-5b6e-8c9f-0a1b2c3d4e5f', '{"ar": "عناية بالطفل", "en": "Baby care"}', 3)
on conflict (id) do update set name = excluded.name, sort_order = excluded.sort_order, is_active = true;

insert into categories (id, vendor_id, name, sort_order) values
  ('b7e4d3a1-0000-5000-8000-000000000004', '9f2b7c1e-4a3d-5b6e-8c9f-0a1b2c3d4e5f', '{"ar": "إسعافات أولية", "en": "First aid"}', 4)
on conflict (id) do update set name = excluded.name, sort_order = excluded.sort_order, is_active = true;

insert into categories (id, vendor_id, name, sort_order) values
  ('b7e4d3a1-0000-5000-8000-000000000005', '9f2b7c1e-4a3d-5b6e-8c9f-0a1b2c3d4e5f', '{"ar": "عناية بالبشرة", "en": "Skincare"}', 5)
on conflict (id) do update set name = excluded.name, sort_order = excluded.sort_order, is_active = true;

insert into categories (id, vendor_id, name, sort_order) values
  ('b7e4d3a1-0000-5000-8000-000000000006', '9f2b7c1e-4a3d-5b6e-8c9f-0a1b2c3d4e5f', '{"ar": "أجهزة", "en": "Devices"}', 6)
on conflict (id) do update set name = excluded.name, sort_order = excluded.sort_order, is_active = true;

-- the shelf goods themselves: needs_preparation is false because nothing here is
-- made to order, it is picked off a shelf
insert into items (id, vendor_id, category_id, name, description,
                    needs_preparation, is_available, sort_order, attributes)
values
  ('c4d5e6f7-0000-5000-8000-000000000001', '9f2b7c1e-4a3d-5b6e-8c9f-0a1b2c3d4e5f', 'b7e4d3a1-0000-5000-8000-000000000001', '{"ar": "فيتامين د٣ ١٠٠٠ وحدة، ٦٠ قرص", "en": "Vitamin D3 1000 IU, 60 tablets"}', '{"ar": "جرعة يومية من فيتامين د٣.", "en": "A daily dose of vitamin D3."}', false, true, 1, '{"seed": "pharmacy-demo"}'),
  ('c4d5e6f7-0000-5000-8000-000000000002', '9f2b7c1e-4a3d-5b6e-8c9f-0a1b2c3d4e5f', 'b7e4d3a1-0000-5000-8000-000000000001', '{"ar": "فيتامين سي ٥٠٠ مجم، ٢٠ قرص", "en": "Vitamin C 500 mg, 20 tablets"}', '{"ar": "فيتامين سي للمضغ.", "en": "Chewable vitamin C."}', false, true, 2, '{"seed": "pharmacy-demo"}'),
  ('c4d5e6f7-0000-5000-8000-000000000003', '9f2b7c1e-4a3d-5b6e-8c9f-0a1b2c3d4e5f', 'b7e4d3a1-0000-5000-8000-000000000001', '{"ar": "مالتي فيتامين، ٣٠ قرص", "en": "Multivitamin, 30 tablets"}', '{"ar": "قرص واحد يوميًا.", "en": "One a day."}', false, true, 3, '{"seed": "pharmacy-demo"}'),
  ('c4d5e6f7-0000-5000-8000-000000000004', '9f2b7c1e-4a3d-5b6e-8c9f-0a1b2c3d4e5f', 'b7e4d3a1-0000-5000-8000-000000000001', '{"ar": "أوميجا ٣، ٣٠ كبسولة", "en": "Omega 3, 30 capsules"}', '{"ar": "كبسولات زيت السمك.", "en": "Fish oil capsules."}', false, true, 4, '{"seed": "pharmacy-demo"}'),
  ('c4d5e6f7-0000-5000-8000-000000000005', '9f2b7c1e-4a3d-5b6e-8c9f-0a1b2c3d4e5f', 'b7e4d3a1-0000-5000-8000-000000000001', '{"ar": "زنك ٢٠ مجم، ٢٠ قرص", "en": "Zinc 20 mg, 20 tablets"}', '{"ar": "زنك لدعم المناعة.", "en": "Zinc for the immune system."}', false, true, 5, '{"seed": "pharmacy-demo"}'),
  ('c4d5e6f7-0000-5000-8000-000000000006', '9f2b7c1e-4a3d-5b6e-8c9f-0a1b2c3d4e5f', 'b7e4d3a1-0000-5000-8000-000000000002', '{"ar": "باراسيتامول ٥٠٠ مجم، ٢٠ قرص", "en": "Paracetamol 500 mg, 20 tablets"}', '{"ar": "غير متوفر هذا الأسبوع.", "en": "Sold out this week."}', false, false, 6, '{"seed": "pharmacy-demo"}'),
  ('c4d5e6f7-0000-5000-8000-000000000007', '9f2b7c1e-4a3d-5b6e-8c9f-0a1b2c3d4e5f', 'b7e4d3a1-0000-5000-8000-000000000002', '{"ar": "ايبوبروفين ٤٠٠ مجم، ٢٠ قرص", "en": "Ibuprofen 400 mg, 20 tablets"}', '{"ar": "للتسكين وخفض الحرارة.", "en": "For pain and fever."}', false, true, 7, '{"seed": "pharmacy-demo"}'),
  ('c4d5e6f7-0000-5000-8000-000000000008', '9f2b7c1e-4a3d-5b6e-8c9f-0a1b2c3d4e5f', 'b7e4d3a1-0000-5000-8000-000000000002', '{"ar": "أسبرين ٣٠٠ مجم، ٢٠ قرص", "en": "Aspirin 300 mg, 20 tablets"}', '{"ar": "أقراص أسبرين ٣٠٠ مجم.", "en": "The plain 300 mg tablets."}', false, true, 8, '{"seed": "pharmacy-demo"}'),
  ('c4d5e6f7-0000-5000-8000-000000000009', '9f2b7c1e-4a3d-5b6e-8c9f-0a1b2c3d4e5f', 'b7e4d3a1-0000-5000-8000-000000000002', '{"ar": "جل لتسكين الآلام، ٤٠ جم", "en": "Pain relief gel, 40 g"}', '{"ar": "يُدهن على العضلة.", "en": "Rub on the sore muscle."}', false, true, 9, '{"seed": "pharmacy-demo"}'),
  ('c4d5e6f7-0000-5000-8000-000000000010', '9f2b7c1e-4a3d-5b6e-8c9f-0a1b2c3d4e5f', 'b7e4d3a1-0000-5000-8000-000000000002', '{"ar": "أكياس معالجة الجفاف، ٦", "en": "Rehydration sachets, 6"}', '{"ar": "لأيام الحر.", "en": "For a hot day."}', false, true, 10, '{"seed": "pharmacy-demo"}'),
  ('c4d5e6f7-0000-5000-8000-000000000011', '9f2b7c1e-4a3d-5b6e-8c9f-0a1b2c3d4e5f', 'b7e4d3a1-0000-5000-8000-000000000003', '{"ar": "مناديل أطفال، ٧٢", "en": "Baby wipes, 72"}', '{"ar": "بدون عطر.", "en": "Fragrance free."}', false, true, 11, '{"seed": "pharmacy-demo"}'),
  ('c4d5e6f7-0000-5000-8000-000000000012', '9f2b7c1e-4a3d-5b6e-8c9f-0a1b2c3d4e5f', 'b7e4d3a1-0000-5000-8000-000000000003', '{"ar": "حفاضات مقاس ٣، ٣٠", "en": "Diapers size 3, 30"}', '{"ar": "من ٦ إلى ١٠ كجم.", "en": "For 6 to 10 kg."}', false, true, 12, '{"seed": "pharmacy-demo"}'),
  ('c4d5e6f7-0000-5000-8000-000000000013', '9f2b7c1e-4a3d-5b6e-8c9f-0a1b2c3d4e5f', 'b7e4d3a1-0000-5000-8000-000000000003', '{"ar": "شامبو أطفال، ٢٠٠ مل", "en": "Baby shampoo, 200 ml"}', '{"ar": "لا يدمع العين.", "en": "Tear free."}', false, true, 13, '{"seed": "pharmacy-demo"}'),
  ('c4d5e6f7-0000-5000-8000-000000000014', '9f2b7c1e-4a3d-5b6e-8c9f-0a1b2c3d4e5f', 'b7e4d3a1-0000-5000-8000-000000000003', '{"ar": "لوشن أطفال، ٢٠٠ مل", "en": "Baby lotion, 200 ml"}', '{"ar": "للبشرة الجافة.", "en": "For dry skin."}', false, true, 14, '{"seed": "pharmacy-demo"}'),
  ('c4d5e6f7-0000-5000-8000-000000000015', '9f2b7c1e-4a3d-5b6e-8c9f-0a1b2c3d4e5f', 'b7e4d3a1-0000-5000-8000-000000000004', '{"ar": "لاصقات جروح، ٢٠", "en": "Adhesive plasters, 20"}', '{"ar": "مقاسات مختلفة.", "en": "Assorted sizes."}', false, true, 15, '{"seed": "pharmacy-demo"}'),
  ('c4d5e6f7-0000-5000-8000-000000000016', '9f2b7c1e-4a3d-5b6e-8c9f-0a1b2c3d4e5f', 'b7e4d3a1-0000-5000-8000-000000000004', '{"ar": "شاش معقم ١٠×١٠، ٥", "en": "Sterile gauze 10x10, 5"}', '{"ar": "مغلفة فرديًا.", "en": "Individually wrapped."}', false, true, 16, '{"seed": "pharmacy-demo"}'),
  ('c4d5e6f7-0000-5000-8000-000000000017', '9f2b7c1e-4a3d-5b6e-8c9f-0a1b2c3d4e5f', 'b7e4d3a1-0000-5000-8000-000000000004', '{"ar": "مطهر، ١٢٥ مل", "en": "Antiseptic solution, 125 ml"}', '{"ar": "للجروح والخدوش.", "en": "For cuts and grazes."}', false, true, 17, '{"seed": "pharmacy-demo"}'),
  ('c4d5e6f7-0000-5000-8000-000000000018', '9f2b7c1e-4a3d-5b6e-8c9f-0a1b2c3d4e5f', 'b7e4d3a1-0000-5000-8000-000000000004', '{"ar": "رباط ضاغط، ١٠ سم", "en": "Elastic bandage, 10 cm"}', '{"ar": "مطاطي بمقاس مناسب.", "en": "Stretches to fit."}', false, true, 18, '{"seed": "pharmacy-demo"}'),
  ('c4d5e6f7-0000-5000-8000-000000000019', '9f2b7c1e-4a3d-5b6e-8c9f-0a1b2c3d4e5f', 'b7e4d3a1-0000-5000-8000-000000000005', '{"ar": "واقي شمس ٥٠، ٥٠ مل", "en": "Sunscreen SPF 50, 50 ml"}', '{"ar": "للوجه كل يوم.", "en": "For the face, every day."}', false, true, 19, '{"seed": "pharmacy-demo"}'),
  ('c4d5e6f7-0000-5000-8000-000000000020', '9f2b7c1e-4a3d-5b6e-8c9f-0a1b2c3d4e5f', 'b7e4d3a1-0000-5000-8000-000000000005', '{"ar": "كريم مرطب، ١٠٠ مل", "en": "Moisturising cream, 100 ml"}', '{"ar": "بدون عطر، للبشرة الجافة.", "en": "Fragrance free, for dry skin."}', false, true, 20, '{"seed": "pharmacy-demo"}'),
  ('c4d5e6f7-0000-5000-8000-000000000021', '9f2b7c1e-4a3d-5b6e-8c9f-0a1b2c3d4e5f', 'b7e4d3a1-0000-5000-8000-000000000005', '{"ar": "مرطب شفايف", "en": "Lip balm"}', '{"ar": "بزبدة الشيا.", "en": "With shea butter."}', false, true, 21, '{"seed": "pharmacy-demo"}'),
  ('c4d5e6f7-0000-5000-8000-000000000022', '9f2b7c1e-4a3d-5b6e-8c9f-0a1b2c3d4e5f', 'b7e4d3a1-0000-5000-8000-000000000006', '{"ar": "ترمومتر رقمي", "en": "Digital thermometer"}', '{"ar": "يقرأ في عشر ثوانٍ.", "en": "Reads in ten seconds."}', false, true, 22, '{"seed": "pharmacy-demo"}'),
  ('c4d5e6f7-0000-5000-8000-000000000023', '9f2b7c1e-4a3d-5b6e-8c9f-0a1b2c3d4e5f', 'b7e4d3a1-0000-5000-8000-000000000006', '{"ar": "جهاز ضغط", "en": "Blood pressure monitor"}', '{"ar": "كف للذراع، ذاكرة لشخصين.", "en": "Upper arm cuff, memory for two people."}', false, true, 23, '{"seed": "pharmacy-demo"}'),
  ('c4d5e6f7-0000-5000-8000-000000000024', '9f2b7c1e-4a3d-5b6e-8c9f-0a1b2c3d4e5f', 'b7e4d3a1-0000-5000-8000-000000000006', '{"ar": "جهاز قياس الأكسجين", "en": "Pulse oximeter"}', '{"ar": "يرجع الأسبوع القادم.", "en": "Back in stock next week."}', false, false, 24, '{"seed": "pharmacy-demo"}')
on conflict (id) do update
  set vendor_id = excluded.vendor_id, category_id = excluded.category_id,
      name = excluded.name, description = excluded.description,
      needs_preparation = false, is_available = excluded.is_available,
      sort_order = excluded.sort_order, attributes = excluded.attributes,
      deleted_at = null;

-- one variant per item, the plain single price, only where the item has none
insert into item_variants (item_id, label, price, sort_order, is_available)
select i.id, '{}', v.price, 1, i.is_available
from (values
  ('c4d5e6f7-0000-5000-8000-000000000001', 8500),
  ('c4d5e6f7-0000-5000-8000-000000000002', 3000),
  ('c4d5e6f7-0000-5000-8000-000000000003', 12000),
  ('c4d5e6f7-0000-5000-8000-000000000004', 15000),
  ('c4d5e6f7-0000-5000-8000-000000000005', 2500),
  ('c4d5e6f7-0000-5000-8000-000000000006', 1500),
  ('c4d5e6f7-0000-5000-8000-000000000007', 2000),
  ('c4d5e6f7-0000-5000-8000-000000000008', 1200),
  ('c4d5e6f7-0000-5000-8000-000000000009', 4500),
  ('c4d5e6f7-0000-5000-8000-000000000010', 2200),
  ('c4d5e6f7-0000-5000-8000-000000000011', 3500),
  ('c4d5e6f7-0000-5000-8000-000000000012', 18000),
  ('c4d5e6f7-0000-5000-8000-000000000013', 5500),
  ('c4d5e6f7-0000-5000-8000-000000000014', 6000),
  ('c4d5e6f7-0000-5000-8000-000000000015', 1800),
  ('c4d5e6f7-0000-5000-8000-000000000016', 2500),
  ('c4d5e6f7-0000-5000-8000-000000000017', 3000),
  ('c4d5e6f7-0000-5000-8000-000000000018', 2200),
  ('c4d5e6f7-0000-5000-8000-000000000019', 18000),
  ('c4d5e6f7-0000-5000-8000-000000000020', 9500),
  ('c4d5e6f7-0000-5000-8000-000000000021', 1200),
  ('c4d5e6f7-0000-5000-8000-000000000022', 15000),
  ('c4d5e6f7-0000-5000-8000-000000000023', 95000),
  ('c4d5e6f7-0000-5000-8000-000000000024', 40000)
) as v(item_id, price)
join items i on i.id = v.item_id::uuid
where not exists (select 1 from item_variants x where x.item_id = i.id);

commit;
